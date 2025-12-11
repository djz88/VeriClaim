from django.test import TestCase
from django.urls import reverse
from .models import Claim, Evidence, Tag, VerificationLog
from users.models import User, Notification
from django.contrib.contenttypes.models import ContentType
from django.contrib.admin.sites import AdminSite
from .admin import ClaimAdmin
from django.contrib.auth.models import Permission
from rest_framework.test import APITestCase
from rest_framework import status
from unittest.mock import patch
from django.test import override_settings


class ClaimModelTest(TestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='testuser', password='password123')

    def test_claim_creation(self):
        claim = Claim.objects.create(
            author=self.user,
            statement='Test Claim'
        )
        self.assertEqual(claim.author, self.user)
        self.assertEqual(claim.statement, 'Test Claim')
        self.assertEqual(claim.process_status, Claim.ProcessStatus.DRAFT)


class ClaimViewsTest(TestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='testuser', password='password123')
        self.editor = User.objects.create_user(username='editor', password='password123', is_verified_editor=True)
        self.tag = Tag.objects.create(name='Politics', slug='politics')
        self.claim = Claim.objects.create(author=self.user, statement='Test Claim')
        self.claim.tags.add(self.tag)

    def test_claim_list_view(self):
        self.claim.process_status = Claim.ProcessStatus.UNVERIFIED
        self.claim.save()
        response = self.client.get(reverse('claims:claim_list'))
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'Test Claim')
        self.assertTemplateUsed(response, 'claims/claim_list.html')

    def test_claim_list_view_with_tag_filter(self):
        self.claim.process_status = Claim.ProcessStatus.UNVERIFIED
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
            'statement': 'New Claim',
            'submitter_context': 'Context',
            'tags': [self.tag.pk],
            'evidence-TOTAL_FORMS': '1',
            'evidence-INITIAL_FORMS': '0',
            'evidence-MIN_NUM_FORMS': '0',
            'evidence-MAX_NUM_FORMS': '1000',
            'evidence-0-url': 'http://example.com',
            'evidence-0-description': 'evidence',
        }
        response = self.client.post(reverse('claims:claim_create'), data)
        self.assertEqual(response.status_code, 302)  # Redirect
        self.assertTrue(Claim.objects.filter(statement='New Claim').exists())
        new_claim = Claim.objects.get(statement='New Claim')
        self.assertEqual(new_claim.evidence.count(), 1)

    def test_update_claim_status_view(self):
        self.client.login(username='editor', password='password123')
        response = self.client.post(reverse('claims:update_status', kwargs={'pk': self.claim.pk}), {'truthfulness': 'TRUE'})
        self.assertEqual(response.status_code, 302)
        self.claim.refresh_from_db()
        self.assertEqual(self.claim.truthfulness_status, Claim.TruthfulnessStatus.TRUE)
        self.assertEqual(self.claim.process_status, Claim.ProcessStatus.VERIFIED_BY_HUMAN)

    def test_search_view(self):
        response = self.client.get(reverse('search') + '?q=Test')
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'Test Claim')
        self.assertTemplateUsed(response, 'claims/search_results.html')


class NotificationSignalTest(TestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='testuser', password='password123')
        self.claim = Claim.objects.create(author=self.user, statement='Test Claim', truthfulness_status=Claim.TruthfulnessStatus.NEEDS_INFO)

    def test_notification_created_on_verify(self):
        self.claim.truthfulness_status = Claim.TruthfulnessStatus.TRUE
        self.claim.save()

        content_type = ContentType.objects.get_for_model(Claim)
        notification_exists = Notification.objects.filter(
            recipient=self.user,
            target_object_id=self.claim.pk,
            target_content_type=content_type,
        ).exists()

        self.assertTrue(notification_exists)


class AdminAndPermissionsTest(TestCase):
    def setUp(self):
        self.site = AdminSite()
        self.user = User.objects.create_user(username='testuser', password='password123')
        self.editor = User.objects.create_user(username='editor', password='password123', is_staff=True, is_verified_editor=True)
        change_perm = Permission.objects.get(codename='change_claim')
        self.editor.user_permissions.add(change_perm)
        self.claim = Claim.objects.create(author=self.user, statement='Admin Test Claim', process_status=Claim.ProcessStatus.UNVERIFIED)

    @override_settings(USE_AI_AGENTS=True)
    def test_trigger_ai_verification_admin_action(self):
        try:
            from claims.tasks import verify_claim_with_ai
        except ImportError:
            self.skipTest("AI tasks are not installed. Skipping AI admin action test.")

        with patch('claims.tasks.verify_claim_with_ai.delay') as mock_delay:
            self.client.login(username='editor', password='password123')

            url = reverse('admin:claims_claim_changelist')

            data = {
                'action': 'verify_claims_with_ai',
                '_selected_action': [str(self.claim.id)],
            }

            response = self.client.post(url, data, follow=True)

            self.assertEqual(response.status_code, 200)
            mock_delay.assert_called_once_with(self.claim.id)

            from django.utils.translation import gettext_lazy as _
            messages = list(response.context['messages'])
            self.assertEqual(len(messages), 1)
            expected_message = _(f"AI verification has been queued for 1 claims.")
            self.assertEqual(str(messages[0]), str(expected_message))

    def test_claim_status_change_in_admin_creates_log(self):
        self.client.login(username='editor', password='password123')

        form_data = {
            'statement': 'Admin Test Claim',
            'submitter_context': 'Context',
            'author': self.user.id,
            'truthfulness_status': Claim.TruthfulnessStatus.TRUE,
            'process_status': Claim.ProcessStatus.VERIFIED_BY_HUMAN,
            'change_reason': 'Verified by editor in admin.',
        }

        response = self.client.post(reverse('admin:claims_claim_change', args=[self.claim.id]), data=form_data)
        self.assertEqual(response.status_code, 302)  # Redirect on success

        self.claim.refresh_from_db()
        self.assertEqual(self.claim.truthfulness_status, Claim.TruthfulnessStatus.TRUE)
        self.assertEqual(self.claim.process_status, Claim.ProcessStatus.VERIFIED_BY_HUMAN)

        log_exists = VerificationLog.objects.filter(
            claim=self.claim,
            new_truthfulness=Claim.TruthfulnessStatus.TRUE,
            notes='Verified by editor in admin.'
        ).exists()
        self.assertTrue(log_exists, "VerificationLog should be created when status is changed in admin")

    def test_non_editor_cannot_update_status(self):
        self.client.login(username='testuser', password='password123')
        response = self.client.post(reverse('claims:update_status', kwargs={'pk': self.claim.pk}), {'truthfulness': 'TRUE'})
        self.assertEqual(response.status_code, 403, "Regular users should get 403 Forbidden")

    def test_author_cannot_edit_published_claim(self):
        from django.utils import translation
        translation.activate('en')
        self.client.login(username='testuser', password='password123')
        self.claim.process_status = Claim.ProcessStatus.UNVERIFIED  # No longer a draft
        self.claim.save()

        response = self.client.get(reverse('claims:claim_edit', kwargs={'pk': self.claim.pk}))
        self.assertEqual(response.status_code, 403, "Authors should not be able to edit non-draft claims")


class ApiTest(APITestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='testuser', password='password123')
        self.editor = User.objects.create_user(username='editor', password='password123', is_verified_editor=True)
        self.claim = Claim.objects.create(author=self.user, statement='API Test Claim', process_status=Claim.ProcessStatus.UNVERIFIED)

    def test_claim_list_api(self):
        self.client.force_authenticate(user=self.user)
        response = self.client.get(reverse('claim-list'))
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(len(response.data), 1)

    def test_claim_verify_api(self):
        self.client.force_authenticate(user=self.editor)
        url = reverse('claim-verify', kwargs={'pk': self.claim.pk})
        data = {'truthfulness': 'TR', 'notes': 'Verified via API'}

        response = self.client.post(url, data)
        self.assertEqual(response.status_code, status.HTTP_200_OK)

        self.claim.refresh_from_db()
        self.assertEqual(self.claim.truthfulness_status, Claim.TruthfulnessStatus.TRUE)
        self.assertEqual(self.claim.process_status, Claim.ProcessStatus.VERIFIED_BY_HUMAN)

        log = VerificationLog.objects.get(claim=self.claim)
        self.assertIn('API Verification:', log.notes)
        self.assertIn('Verified via API', log.notes)

    def test_claim_creation_api(self):
        self.client.force_authenticate(user=self.user)
        url = reverse('claim-list')
        data = {'statement': 'New API Claim', 'submitter_context': 'desc'}
        response = self.client.post(url, data)
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertTrue(Claim.objects.filter(statement='New API Claim').exists())

    def test_evidence_api(self):
        self.client.force_authenticate(user=self.user)

        list_url = reverse('evidence-list')
        response = self.client.get(list_url)
        self.assertEqual(response.status_code, status.HTTP_200_OK)

        create_data = {
            'claim': self.claim.pk,
            'url': 'http://evidence.com/source',
            'description': 'A new piece of evidence.',
            'is_primary_source': True
        }
        response = self.client.post(list_url, create_data)
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertTrue(Evidence.objects.filter(url='http://evidence.com/source').exists())
        self.assertEqual(self.claim.evidence.count(), 1)

