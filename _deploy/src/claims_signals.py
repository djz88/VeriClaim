from django.db.models.signals import pre_save, post_save
from django.dispatch import receiver
from .models import Claim
from users.models import Notification

@receiver(pre_save, sender=Claim)
def store_previous_status(sender, instance, **kwargs):
    """
    Store the original status on the instance before it's saved.
    """
    if instance.pk:
        try:
            instance._previous_status = Claim.objects.get(pk=instance.pk).status
        except Claim.DoesNotExist:
            instance._previous_status = None
    else:
        instance._previous_status = None


@receiver(post_save, sender=Claim)
def create_claim_notification(sender, instance, created, **kwargs):
    """
    Create a notification when a claim's status changes to Verified or Rejected.
    """
    if created or not hasattr(instance, '_previous_status'):
        return

    # Check if the status has actually changed and is not the same as the old one
    if instance._previous_status and instance._previous_status != instance.status:
        if instance.status == Claim.VerificationStatus.VERIFIED:
            verb = f"Your claim '{instance.title}' was verified."
            severity = Notification.Severity.SUCCESS
            Notification.objects.create(
                recipient=instance.author,
                verb=verb,
                target_object=instance,
                severity=severity
            )
        elif instance.status == Claim.VerificationStatus.REJECTED:
            verb = f"Your claim '{instance.title}' was rejected."
            severity = Notification.Severity.DANGER
            Notification.objects.create(
                recipient=instance.author,
                verb=verb,
                target_object=instance,
                severity=severity
            )