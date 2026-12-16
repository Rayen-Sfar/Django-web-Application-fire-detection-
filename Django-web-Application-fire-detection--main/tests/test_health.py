from unittest.mock import patch

from django.test import RequestFactory, SimpleTestCase

from mymap.health import healthz, readyz


class HealthEndpointTests(SimpleTestCase):
    def setUp(self):
        self.request = RequestFactory().get('/')

    def test_liveness_reports_ok(self):
        response = healthz(self.request)

        self.assertEqual(response.status_code, 200)
        self.assertJSONEqual(response.content, {'status': 'ok'})

    @patch('mymap.health.MigrationExecutor')
    def test_readiness_reports_ready_when_database_and_migrations_are_ready(self, executor):
        executor.return_value.migration_plan.return_value = []

        response = readyz(self.request)

        self.assertEqual(response.status_code, 200)
        self.assertJSONEqual(response.content, {'status': 'ready'})

    @patch('mymap.health.MigrationExecutor', side_effect=Exception('database unavailable'))
    def test_readiness_reports_unavailable_when_database_fails(self, _executor):
        response = readyz(self.request)

        self.assertEqual(response.status_code, 503)
        self.assertJSONEqual(response.content, {'status': 'unavailable'})

    @patch('mymap.health.MigrationExecutor')
    def test_readiness_waits_for_pending_migrations(self, executor):
        executor.return_value.migration_plan.return_value = [('alerts', '0001_initial')]

        response = readyz(self.request)

        self.assertEqual(response.status_code, 503)
        self.assertJSONEqual(response.content, {'status': 'migrations_pending'})