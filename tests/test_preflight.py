import unittest
from pathlib import Path
from unittest.mock import Mock, patch, MagicMock
from scripts import preflight as gate

SHA = 'a' * 40
ENV = dict(GITHUB_REPOSITORY=gate.REPO, GITHUB_REF='refs/heads/main',
           GITHUB_EVENT_NAME='workflow_dispatch', GITHUB_RUN_ATTEMPT='1',
           VERSION='0.1.0', CONFIRM='DastaExcelInspector 0.1.0', APPROVED_SHA=SHA, GITHUB_SHA=SHA)


class GateTest(unittest.TestCase):
    def setUp(self):
        self.dist = Path('out')
        self.zip = (self.dist / 'DastaExcelInspector-0.1.0.zip').read_bytes()
        self.bad = None

    def get(self, url, expected=200):
        if '/commits/' in url:
            return '{"sha":"' + (SHA if self.bad != 'moved' else 'b'*40) + '"}'
        if url.endswith('.zip'):
            return b'changed' if self.bad == 'zip' else self.zip
        if url in gate.GUIDES:
            if self.bad == url:
                return b'not yet live'
            return b'id="powershell" Test-DastaExcelExport ' + gate.REPO.encode()
        if url == gate.CATALOG:
            item = '<entry/>' if self.bad == 'taken' else ''
            return '<feed xmlns="http://www.w3.org/2005/Atom">' + item + '</feed>'
        self.assertEqual(expected, 404)
        if self.bad == 'live':
            raise SystemExit('Existing version')
        return b''

    def test_read_token_only_on_commit_checks(self):
        def response(url):
            reply = MagicMock()
            reply.__enter__.return_value = reply
            reply.status, reply.url = 200, url
            reply.read.return_value = b"example"
            return reply

        with patch.dict(gate.os.environ, {"GH_TOKEN": "mock"}), patch.object(gate, "build_opener") as build:
            url = gate.API + "/commits/heads/main"
            build.return_value.open.return_value = response(url)
            gate.fetch(url)
            request = build.return_value.open.call_args.args[0]
            self.assertEqual(request.get_header("Authorization"), "Bearer mock")
            self.assertIsNone(build.call_args.args[0].redirect_request())
            with patch.object(gate, "urlopen") as anonymous:
                for url in gate.GUIDES + [gate.CATALOG, "https://github.com/" + gate.REPO]:
                    anonymous.return_value = response(url)
                    gate.fetch(url)
                    self.assertFalse(anonymous.call_args.args[0].has_header("Authorization"))

    def test_allowed(self):
        gate.check(ENV, self.get, self.dist)

    def test_wrong_inputs_before_network(self):
        for key in ENV:
            with self.subTest(key=key):
                get = Mock()
                with self.assertRaises(SystemExit):
                    gate.check(dict(ENV, **{key: 'invalid'}), get, self.dist)
                get.assert_not_called()

    def test_remote_mismatches(self):
        for self.bad in ['moved', 'zip', 'taken', 'live', *gate.GUIDES]:
            with self.subTest(case=self.bad), self.assertRaises(SystemExit):
                gate.check(ENV, self.get, self.dist)
