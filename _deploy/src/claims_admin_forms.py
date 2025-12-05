from django import forms
from .models import Claim

class VerificationNotesForm(forms.Form):
    notes = forms.CharField(
        widget=forms.Textarea(attrs={'rows': 4}),
        help_text="Please provide a reason for this status change. This will be logged."
    )

class ClaimAdminForm(forms.ModelForm):
    change_reason = forms.CharField(
        widget=forms.Textarea(attrs={'rows': 4}),
        required=False,
        help_text="Provide a reason if you are changing the claim's status. This will be logged."
    )

    class Meta:
        model = Claim
        fields = '__all__'
