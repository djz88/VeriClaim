from django import forms
from django.forms import inlineformset_factory
from .models import Claim, Evidence

class ClaimForm(forms.ModelForm):
    class Meta:
        model = Claim
        fields = ['statement', 'submitter_context', 'tags']
        widgets = {
            'statement': forms.Textarea(attrs={'class': 'form-control', 'rows': 3}),
            'submitter_context': forms.Textarea(attrs={'class': 'form-control', 'rows': 5}),
            'tags': forms.SelectMultiple(attrs={'class': 'form-control'}),
        }

EvidenceFormSet = inlineformset_factory(
    Claim,
    Evidence,
    fields=('url', 'description', 'is_primary_source'),
    extra=1,
    can_delete=True,
    widgets={
        'url': forms.URLInput(attrs={'class': 'form-control', 'placeholder': 'https://example.com (Optional)'}),
        'description': forms.Textarea(attrs={'class': 'form-control', 'rows': 3, 'placeholder': 'Provide a quote, summary, or observation...'}),
    }
)
