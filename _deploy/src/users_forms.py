from allauth.account.forms import LoginForm, SignupForm
from django import forms

class FormStylingMixin:
    """A mixin to apply consistent styling to form fields."""
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        for field_name, field in self.fields.items():
            # Add the 'form-control' class for styling.
            widget_class = field.widget.attrs.get('class', '')
            if 'form-control' not in widget_class:
                field.widget.attrs['class'] = f'{widget_class} form-control w-full'.strip()
            
            # Add a placeholder if one doesn't exist.
            if not field.widget.attrs.get('placeholder'):
                 field.widget.attrs['placeholder'] = field.label or field_name.replace('_', ' ').title()

class CustomLoginForm(FormStylingMixin, LoginForm):
    """Custom login form with consistent styling."""
    pass

class CustomSignupForm(FormStylingMixin, SignupForm):
    """Custom signup form with consistent styling."""
    pass
