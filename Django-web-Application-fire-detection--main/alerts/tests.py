from django.contrib.auth.models import AnonymousUser
from django.test import RequestFactory, SimpleTestCase

from alerts.views import send_alert


class AlertAccessTests(SimpleTestCase):
	def test_anonymous_user_is_redirected_to_client_login(self):
		request = RequestFactory().get('/send_alert/')
		request.user = AnonymousUser()

		response = send_alert(request)

		self.assertEqual(response.status_code, 302)
		self.assertIn('/connect_as/client/', response['Location'])
