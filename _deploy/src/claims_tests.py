from django.test import TestCase
from django.urls import reverse
from .models import Claim, Evidence, Tag
from users.models import User, Notification
from django.contrib.contenttypes.models import ContentType

class ClaimModelTest(TestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='testuser', password='password123')

    def test_claim_creation(self):
        claim = Claim.objects.create(
            author=self.user,
            title='Test Claim',
            description='Test Description'
        )
        self.assertEqual(claim.author, self.user)
        self.assertEqual(claim.title, 'Test Claim')
        self.assertEqual(claim.status, Claim.VerificationStatus.DRAFT)

class ClaimViewsTest(TestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='testuser', password='password123')
        self.editor = User.objects.create_user(username='editor', password='password123', is_verified_editor=True)
        self.tag = Tag.objects.create(name='Politics', slug='politics')
        self.claim = Claim.objects.create(author=self.user, title='Test Claim')
        self.claim.tags.add(self.tag)

    def test_claim_list_view(self):
        self.claim.status = Claim.VerificationStatus.UNVERIFIED
        self.claim.save()
        response = self.client.get(reverse('claims:claim_list'))
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'Test Claim')
        self.assertTemplateUsed(response, 'claims/claim_list.html')

    def test_claim_list_view_with_tag_filter(self):
        self.claim.status = Claim.VerificationStatus.UNVERIFIED
        self.claim.save()
        response = self.client.get(reverse('claims:claim_list') + '?tag=politics')
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'Test Claim')

    def test_claim_detail_view(self):
        response = self.client.get(reverse('claims:claim_detail', kwargs={'pk': self.claim.pk}))
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'Test Claim')
        self.assertTemplateUsed(response, 'claims/claim_detail.html')

    def test_claim_create_view(self):
        self.client.login(username='testuser', password='password123')
        response = self.client.get(reverse('claims:claim_create'))
        self.assertEqual(response.status_code, 200)
        self.assertTemplateUsed(response, 'claims/claim_form.html')

    def test_claim_create_view_post(self):
        self.client.login(username='testuser', password='password123')
        data = {
            'title': 'New Claim',
            'description': 'New Description',
            'verification_context': 'Context',
            'tags': [self.tag.pk],
            'evidence-TOTAL_FORMS': '1',
            'evidence-INITIAL_FORMS': '0',
            'evidence-MIN_NUM_FORMS': '0',
            'evidence-MAX_NUM_FORMS': '1000',
            'evidence-0-url': 'http://example.com',
            'evidence-0-description': 'evidence',
        }
        response = self.client.post(reverse('claims:claim_create'), data)
        self.assertEqual(response.status_code, 302) # Redirect
        self.assertTrue(Claim.objects.filter(title='New Claim').exists())
        new_claim = Claim.objects.get(title='New Claim')
        self.assertEqual(new_claim.evidence.count(), 1)

    def test_update_claim_status_view(self):
        self.client.login(username='editor', password='password123')
        response = self.client.post(reverse('claims:update_status', kwargs={'pk': self.claim.pk}), {'status': 'VE'})
        self.assertEqual(response.status_code, 302)
        self.claim.refresh_from_db()
        self.assertEqual(self.claim.status, Claim.VerificationStatus.VERIFIED)

    def test_search_view(self):
        response = self.client.get(reverse('search') + '?q=Test')
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'Test Claim')
        self.assertTemplateUsed(response, 'claims/search_results.html')

class NotificationSignalTest(TestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='testuser', password='password123')
        self.claim = Claim.objects.create(author=self.user, title='Test Claim')

    def test_notification_created_on_verify(self):
        self.claim.status = Claim.VerificationStatus.VERIFIED
        self.claim.save()
        
        content_type = ContentType.objects.get_for_model(Claim)
        notification_exists = Notification.objects.filter(
            recipient=self.user,
            target_object_id=self.claim.pk,
            target_content_type=content_type,
        ).exists()
        
        self.assertTrue(notification_exists)
