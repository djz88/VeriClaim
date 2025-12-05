from django.test import TestCase
from django.urls import reverse
from .models import User, Notification
from claims.models import Claim

class UserModelTest(TestCase):
    def test_user_creation(self):
        user = User.objects.create_user(
            username='testuser',
            password='password123',
            email='test@example.com',
            bio='Test bio.',
            reputation_score=10
        )
        self.assertEqual(user.username, 'testuser')
        self.assertEqual(user.bio, 'Test bio.')
        self.assertEqual(user.reputation_score, 10)
        self.assertTrue(user.check_password('password123'))

class NotificationModelTest(TestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='testuser', password='password123')
        self.claim = Claim.objects.create(author=self.user, title='Test Claim', description='Test Description')

    def test_notification_creation(self):
        notification = Notification.objects.create(
            recipient=self.user,
            verb='Test notification',
            target_object=self.claim
        )
        self.assertEqual(notification.recipient, self.user)
        self.assertEqual(notification.verb, 'Test notification')
        self.assertEqual(notification.target_object, self.claim)

class UserProfileViewTest(TestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='testuser', password='password123')
        self.client.login(username='testuser', password='password123')

    def test_profile_view_status_code(self):
        response = self.client.get(reverse('users:profile', kwargs={'username': 'testuser'}))
        self.assertEqual(response.status_code, 200)

    def test_profile_view_template(self):
        response = self.client.get(reverse('users:profile', kwargs={'username': 'testuser'}))
        self.assertTemplateUsed(response, 'users/user_profile.html')

    def test_profile_view_context(self):
        Claim.objects.create(author=self.user, title='Test Claim')
        response = self.client.get(reverse('users:profile', kwargs={'username': 'testuser'}))
        self.assertEqual(response.context['profile'], self.user)
        self.assertEqual(len(response.context['claims']), 1)

class NotificationListViewTest(TestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='testuser', password='password123')
        self.client.login(username='testuser', password='password123')
        self.claim = Claim.objects.create(author=self.user, title='Test Claim')
        Notification.objects.create(recipient=self.user, verb='A notification', target_object=self.claim)

    def test_notification_list_view_status_code(self):
        response = self.client.get(reverse('users:notifications'))
        self.assertEqual(response.status_code, 200)

    def test_notification_list_view_template(self):
        response = self.client.get(reverse('users:notifications'))
        self.assertTemplateUsed(response, 'users/notification_list.html')

    def test_mark_notification_as_read(self):
        notification = Notification.objects.get(recipient=self.user)
        self.assertFalse(notification.is_read)
        response = self.client.get(reverse('users:mark_notification_read', kwargs={'pk': notification.pk}))
        self.assertEqual(response.status_code, 302) # Redirects
        notification.refresh_from_db()
        self.assertTrue(notification.is_read)

class GlobalContextTest(TestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='testuser', password='password123')
        self.client.login(username='testuser', password='password123')
    
    def test_unread_notification_count(self):
        response = self.client.get(reverse('claims:claim_list'))
        self.assertEqual(response.context['unread_notifications_count'], 0)
        claim = Claim.objects.create(author=self.user, title='Test Claim')
        Notification.objects.create(recipient=self.user, verb='A notification', target_object=claim)
        response = self.client.get(reverse('claims:claim_list'))
        self.assertEqual(response.context['unread_notifications_count'], 1)


class LoginRedirectTest(TestCase):
    def setUp(self):
        self.user = User.objects.create_user(username='testuser', password='password123', email='test@example.com')

    def test_login_redirects_successfully(self):
        """
        Verify that after a user logs in, they are redirected to a valid page,
        not a 404. This test will fail until LOGIN_REDIRECT_URL is set.
        """
        login_url = reverse('account_login')
        
        # Log in and check for a redirect
        response = self.client.post(login_url, {
            'login': 'testuser',
            'password': 'password123'
        }, follow=False) # Do not follow the redirect automatically
        
        # We expect a 302 Found redirect
        self.assertEqual(response.status_code, 302)
        
        # Follow the redirect and check the final destination
        redirect_response = self.client.post(login_url, {
            'login': 'testuser',
            'password': 'password123'
        }, follow=True)
        
        # This is the assertion that will fail
        self.assertEqual(redirect_response.status_code, 200)
        
        # We can also check that it doesn't redirect to the default (and broken) '/accounts/profile/'
        self.assertNotEqual(redirect_response.redirect_chain[0][0], '/accounts/profile/')

