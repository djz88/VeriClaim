from django.shortcuts import render, redirect, get_object_or_404
from django.views import View
from django.views.generic import DetailView, ListView
from django.contrib.auth.mixins import LoginRequiredMixin, UserPassesTestMixin
from django.db import transaction
from django.db.models import Q

from .models import Claim, VerificationLog
from .forms import ClaimForm, EvidenceFormSet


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

class ClaimDetailView(DetailView):
    model = Claim
    template_name = 'claims/claim_detail.html'
