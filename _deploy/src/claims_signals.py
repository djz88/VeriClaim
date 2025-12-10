from django.db.models.signals import pre_save, post_save
from django.dispatch import receiver
from .models import Claim
from users.models import Notification

@receiver(pre_save, sender=Claim)
def store_previous_status(sender, instance, **kwargs):
    """
    Store the original truthfulness_status on the instance before it's saved.
    """
    if instance.pk:
        try:
            instance._previous_truthfulness_status = Claim.objects.get(pk=instance.pk).truthfulness_status
        except Claim.DoesNotExist:
            instance._previous_truthfulness_status = None
    else:
        instance._previous_truthfulness_status = None


@receiver(post_save, sender=Claim)
def create_claim_notification(sender, instance, created, **kwargs):
    """
    Create a notification when a claim's truthfulness_status changes to True or False.
    """
    if created or not hasattr(instance, '_previous_truthfulness_status'):
        return

    # Check if the status has actually changed and is not the same as the old one
    if instance._previous_truthfulness_status and instance._previous_truthfulness_status != instance.truthfulness_status:
        if instance.truthfulness_status == Claim.TruthfulnessStatus.TRUE:
            verb = f"Your claim '{instance.statement[:50]}...' was verified as True."
            severity = Notification.Severity.SUCCESS
            Notification.objects.create(
                recipient=instance.author,
                verb=verb,
                target_object=instance,
                severity=severity
            )
        elif instance.truthfulness_status == Claim.TruthfulnessStatus.FALSE:
            verb = f"Your claim '{instance.statement[:50]}...' was verified as False."
            severity = Notification.Severity.DANGER
            Notification.objects.create(
                recipient=instance.author,
                verb=verb,
                target_object=instance,
                severity=severity
            )