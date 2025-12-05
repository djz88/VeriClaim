from django.shortcuts import render, redirect, get_object_or_404
from django.views import View
from django.views.generic import DetailView, ListView
from django.contrib.auth.mixins import LoginRequiredMixin, UserPassesTestMixin
from django.db import transaction
from django.db.models import Q

from .models import Claim, VerificationLog, Evidence
from .forms import ClaimForm, EvidenceFormSet

# --- DRF Imports and API Views ---
from rest_framework import viewsets, permissions, status
from rest_framework.decorators import action
from rest_framework.response import Response
from .serializers import ClaimSerializer, VerificationActionSerializer, EvidenceSerializer


class SearchView(ListView):
    model = Claim
    template_name = 'claims/search_results.html'
    context_object_name = 'claims'

    def get_queryset(self):
        query = self.request.GET.get('q')
        if query:
            return Claim.objects.filter(
                Q(title__icontains=query) |
                Q(description__icontains=query) |
                Q(tags__name__icontains=query)
            ).distinct()
        return Claim.objects.none()

class ClaimListView(ListView):
    model = Claim
    template_name = 'claims/claim_list.html'
    context_object_name = 'claims'
    paginate_by = 10

    def get_queryset(self):
        # Exclude drafts from the main public list
        queryset = super().get_queryset().exclude(status=Claim.VerificationStatus.DRAFT)
        tag_slug = self.request.GET.get('tag')
        if tag_slug:
            queryset = queryset.filter(tags__slug=tag_slug)
        return queryset.order_by('-created_at')

class ClaimCreateView(LoginRequiredMixin, View):
    template_name = 'claims/claim_form.html'

    def get(self, request):
        form = ClaimForm()
        formset = EvidenceFormSet()
        return render(request, self.template_name, {'form': form, 'formset': formset})

    def post(self, request):
        form = ClaimForm(request.POST)
        formset = EvidenceFormSet(request.POST)

        if form.is_valid() and formset.is_valid():
            with transaction.atomic():
                claim = form.save(commit=False)
                claim.author = request.user
                # Status defaults to DRAFT now
                claim.save()
                form.save_m2m()

                formset.instance = claim
                formset.save()
            
            return redirect('claims:claim_detail', pk=claim.pk)

        return render(request, self.template_name, {'form': form, 'formset': formset})

class ClaimUpdateView(LoginRequiredMixin, UserPassesTestMixin, View):
    template_name = 'claims/claim_form.html'

    def test_func(self):
        claim = get_object_or_404(Claim, pk=self.kwargs['pk'])
        # Allow editing only if user is the author and claim is a draft
        return self.request.user == claim.author and claim.status == Claim.VerificationStatus.DRAFT

    def get(self, request, pk):
        claim = get_object_or_404(Claim, pk=pk)
        form = ClaimForm(instance=claim)
        formset = EvidenceFormSet(instance=claim)
        return render(request, self.template_name, {'form': form, 'formset': formset, 'object': claim})

    def post(self, request, pk):
        claim = get_object_or_404(Claim, pk=pk)
        form = ClaimForm(request.POST, instance=claim)
        formset = EvidenceFormSet(request.POST, instance=claim)

        if form.is_valid() and formset.is_valid():
            with transaction.atomic():
                form.save()
                formset.save()
            return redirect('claims:claim_detail', pk=claim.pk)

        return render(request, self.template_name, {'form': form, 'formset': formset, 'object': claim})

class PublishClaimView(LoginRequiredMixin, UserPassesTestMixin, View):
    def test_func(self):
        claim = get_object_or_404(Claim, pk=self.kwargs['pk'])
        return self.request.user == claim.author and claim.status == Claim.VerificationStatus.DRAFT

    def post(self, request, pk):
        claim = get_object_or_404(Claim, pk=pk)
        # Change status from Draft to Unverified to make it public
        claim.status = Claim.VerificationStatus.UNVERIFIED
        claim.save()
        return redirect('claims:claim_detail', pk=claim.pk)

class UpdateClaimStatusView(LoginRequiredMixin, UserPassesTestMixin, View):
    def test_func(self):
        return self.request.user.is_verified_editor

    def post(self, request, pk):
        claim = get_object_or_404(Claim, pk=pk)
        new_status = request.POST.get('status')
        if new_status in [Claim.VerificationStatus.VERIFIED, Claim.VerificationStatus.REJECTED]:
            previous_status = claim.status
            claim.status = new_status
            claim.save()
            VerificationLog.objects.create(
                claim=claim,
                editor=request.user,
                previous_status=previous_status,
                new_status=new_status,
                notes="Status changed via web interface."
            )
        return redirect('claims:claim_detail', pk=claim.pk)

from django.contrib import messages
class TriggerAIVerificationView(LoginRequiredMixin, UserPassesTestMixin, View):
    def test_func(self):
        # Only verified editors can trigger AI verification
        return self.request.user.is_verified_editor

    def post(self, request, pk):
        from .tasks import verify_claim_with_ai # Import the Celery task
        claim = get_object_or_404(Claim, pk=pk)
        
        # Check if claim is already in a final state (optional, but good practice)
        if claim.status in [Claim.VerificationStatus.VERIFIED, Claim.VerificationStatus.REJECTED]:
            messages.warning(request, f"Claim '{claim.title}' is already {claim.get_status_display()}.")
            return redirect('claims:claim_detail', pk=claim.pk)

        # Trigger the Celery task
        verify_claim_with_ai.delay(claim.id)
        messages.success(request, f"AI verification for claim '{claim.title}' has been queued.")
        return redirect('claims:claim_detail', pk=claim.pk)

class ClaimDetailView(DetailView):
    model = Claim
    template_name = 'claims/claim_detail.html'

class IsEditorOrReadOnly(permissions.BasePermission):
    """ Custom permission: only editors can change status via API """
    def has_object_permission(self, request, view, obj):
        if request.method in permissions.SAFE_METHODS:
            return True
        # is_verified_editor is the field on the User model
        return request.user.is_verified_editor or request.user.has_perm('claims.can_verify_claim')

class ClaimViewSet(viewsets.ModelViewSet):
    """
    API Endpoint for claims.
    """
    queryset = Claim.objects.all().order_by('-created_at')
    serializer_class = ClaimSerializer

    def perform_create(self, serializer):
        serializer.save(author=self.request.user)

    @action(detail=True, methods=['post'], permission_classes=[IsEditorOrReadOnly])
    def verify(self, request, pk=None):
        claim = self.get_object()
        serializer = VerificationActionSerializer(data=request.data)
        if serializer.is_valid():
            new_status = serializer.validated_data['status']
            notes = serializer.validated_data['notes']
            
            VerificationLog.objects.create(
                claim=claim,
                editor=request.user,
                previous_status=claim.status,
                new_status=new_status,
                notes=f"API Verification: {notes}"
            )
            
            claim.status = new_status
            claim.save()
            return Response({'status': 'status updated'})
        
        return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)

class EvidenceViewSet(viewsets.ModelViewSet):
    """
    API Endpoint for evidence.
    """
    queryset = Evidence.objects.all()
    serializer_class = EvidenceSerializer
