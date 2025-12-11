from django.shortcuts import render, redirect, get_object_or_404
from django.views import View
from django.views.generic import DetailView, ListView
from django.contrib.auth.mixins import LoginRequiredMixin, UserPassesTestMixin
from django.core.exceptions import PermissionDenied
from django.db import transaction
from django.db.models import Q

from .models import Claim, VerificationLog, Evidence
from .forms import ClaimForm, EvidenceFormSet

# --- DRF Imports and API Views ---
from rest_framework import viewsets, permissions, status
from rest_framework.decorators import action
from django.utils.translation import gettext_lazy as _
from rest_framework.response import Response
from .serializers import ClaimSerializer, VerificationActionSerializer, EvidenceSerializer

_("This is a test translatable string")


class SearchView(ListView):
    model = Claim
    template_name = 'claims/search_results.html'
    context_object_name = 'claims'

    def get_queryset(self):
        query = self.request.GET.get('q')
        if query:
            return Claim.objects.filter(
                Q(statement__icontains=query) |
                Q(submitter_context__icontains=query) |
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
        queryset = super().get_queryset().exclude(process_status=Claim.ProcessStatus.DRAFT)
        
        tag_slug = self.request.GET.get('tag')
        if tag_slug:
            queryset = queryset.filter(tags__slug=tag_slug)
        
        truthfulness = self.request.GET.get('truthfulness')
        if truthfulness in Claim.TruthfulnessStatus.values:
            queryset = queryset.filter(truthfulness_status=truthfulness)
            
        process = self.request.GET.get('process')
        if process in Claim.ProcessStatus.values:
            queryset = queryset.filter(process_status=process)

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
        try:
            claim = Claim.objects.get(pk=self.kwargs['pk'])
        except Claim.DoesNotExist:
            return False
        return self.request.user == claim.author and claim.process_status == Claim.ProcessStatus.DRAFT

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
        try:
            claim = Claim.objects.get(pk=self.kwargs['pk'])
        except Claim.DoesNotExist:
            return False
        return self.request.user == claim.author and claim.process_status == Claim.ProcessStatus.DRAFT

    def post(self, request, pk):
        claim = get_object_or_404(Claim, pk=pk)
        # Change status from Draft to Unverified to make it public
        claim.process_status = Claim.ProcessStatus.UNVERIFIED
        claim.truthfulness_status = Claim.TruthfulnessStatus.NEEDS_INFO
        claim.save()
        return redirect('claims:claim_detail', pk=claim.pk)

class UpdateClaimStatusView(LoginRequiredMixin, UserPassesTestMixin, View):
    def test_func(self):
        return self.request.user.is_verified_editor

    def post(self, request, pk):
        claim = get_object_or_404(Claim, pk=pk)
        new_truthfulness_str = request.POST.get('truthfulness') # Expecting 'TRUE' or 'FALSE'

        new_truthfulness_status = None
        if new_truthfulness_str == 'TRUE':
            new_truthfulness_status = Claim.TruthfulnessStatus.TRUE
        elif new_truthfulness_str == 'FALSE':
            new_truthfulness_status = Claim.TruthfulnessStatus.FALSE
        
        if new_truthfulness_status:
            previous_truthfulness = claim.truthfulness_status
            previous_process_status = claim.process_status

            claim.truthfulness_status = new_truthfulness_status
            claim.process_status = Claim.ProcessStatus.VERIFIED_BY_HUMAN
            claim.save()
            VerificationLog.objects.create(
                claim=claim,
                editor=request.user,
                previous_truthfulness=previous_truthfulness,
                new_truthfulness=new_truthfulness_status,
                previous_process_status=previous_process_status,
                new_process_status=Claim.ProcessStatus.VERIFIED_BY_HUMAN,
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
        if claim.truthfulness_status in [Claim.TruthfulnessStatus.TRUE, Claim.TruthfulnessStatus.FALSE]:
            messages.warning(request, f"Claim '{claim.statement[:80]}...' is already {claim.get_truthfulness_status_display()}.")
            return redirect('claims:claim_detail', pk=claim.pk)

        # Trigger the Celery task
        verify_claim_with_ai.delay(claim.id)
        messages.success(request, f"AI verification for claim '{claim.statement[:80]}...' has been queued.")
        return redirect('claims:claim_detail', pk=claim.pk)

class ClaimDetailView(DetailView):
    model = Claim
    template_name = 'claims/claim_detail.html'

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        # Add the verification logs, most recent first
        context['logs'] = self.object.logs.all().order_by('-timestamp')
        return context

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
            new_truthfulness_str = serializer.validated_data['truthfulness']
            notes = serializer.validated_data['notes']

            new_truthfulness = None
            if new_truthfulness_str == Claim.TruthfulnessStatus.TRUE:
                new_truthfulness = Claim.TruthfulnessStatus.TRUE
            elif new_truthfulness_str == Claim.TruthfulnessStatus.FALSE:
                new_truthfulness = Claim.TruthfulnessStatus.FALSE
            
            if new_truthfulness:
                previous_truthfulness = claim.truthfulness_status
                previous_process_status = claim.process_status

                claim.truthfulness_status = new_truthfulness
                claim.process_status = Claim.ProcessStatus.VERIFIED_BY_HUMAN
                claim.save()

                VerificationLog.objects.create(
                    claim=claim,
                    editor=request.user,
                    previous_truthfulness=previous_truthfulness,
                    new_truthfulness=new_truthfulness,
                    previous_process_status=previous_process_status,
                    new_process_status=Claim.ProcessStatus.VERIFIED_BY_HUMAN,
                    notes=_(f"API Verification: {notes}")
                )
                return Response({'status': 'status updated'})
            else:
                return Response({'truthfulness': 'Invalid truthfulness value provided.'}, status=status.HTTP_400_BAD_REQUEST)
        
        return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)

class EvidenceViewSet(viewsets.ModelViewSet):
    """
    API Endpoint for evidence.
    """
    queryset = Evidence.objects.all()
    serializer_class = EvidenceSerializer