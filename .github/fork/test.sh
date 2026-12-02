#!/bin/sh
# The fork's tests in the mode the fork is deployed in ("nanoRP"): no DynamoDB, no object store, no search
# cluster, and no message handler on the test port. Run by .github/workflows/fork.yml; runs anywhere the hosts
# "postgres" and "valkey" resolve, with the database user allowed to create databases and extensions.
#
# The settings are written here from the development settings, the same way the install repository's
# scripts/temba-fork-tests.sh writes them on a box; the file is ignored by git.
#
# The modules are the fork's own tests (the WhatsApp bridge channel, the event store in Postgres, the sub-path
# URL tags): what the fork adds and what a merge from upstream can break without a conflict. Anything else
# that fails is worth a look.
set -u

umask 077
cat > temba/settings_local.py <<'PY'
# written by .github/fork/test.sh: the test settings of the fork's workflow, ignored by git
from .settings_dev import *  # noqa

_db = DATABASES["default"]
_db.update({"HOST": "postgres", "PORT": "5432", "USER": "temba", "PASSWORD": "temba"})
DATABASES = {"default": _db, "readonly": _db.copy()}

_valkey = "redis://valkey:6379/10"
CACHES["default"]["LOCATION"] = _valkey
CELERY_BROKER_URL = _valkey

# local-first: no DynamoDB, no S3, no Elastic, and no mailroom on the test port
DYNAMO_TABLE_PREFIX = ""
DYNAMO_ENDPOINT_URL = None
STORAGES = {
    "default": {"BACKEND": "django.core.files.storage.FileSystemStorage"},
    "archives": {"BACKEND": "django.core.files.storage.FileSystemStorage"},
    "public": {"BACKEND": "django.core.files.storage.FileSystemStorage"},
    "staticfiles": {"BACKEND": "whitenoise.storage.CompressedStaticFilesStorage"},
}
MAILROOM_URL = "http://127.0.0.1:9"
PY

status=0
uv run python manage.py test --settings=temba.settings_local --noinput \
	temba.channels.types.wuzapi.tests \
	temba.mailroom.tests.test_event_postgres \
	temba.utils.tests.test_url_tags || status=1

# The mode of a deployment with the store on: DynamoDB on (a DynamoDB-compatible server at the suite's "dynamodb"
# host, which accepts only key ids of AWS's form, so the suite signs with the documentation's example credential),
# S3 still off. The fork's own modules again, and the modules that write to or read from the store.
cat > temba/settings_store.py <<'PY'
from .settings_local import *  # noqa
DYNAMO_TABLE_PREFIX = "Test"
DYNAMO_ENDPOINT_URL = "http://dynamodb:8000"
AWS_ACCESS_KEY_ID = "AKIAIOSFODNN7EXAMPLE"
AWS_SECRET_ACCESS_KEY = "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"
AWS_REGION = "us-east-1"
PY
uv run python manage.py test --settings=temba.settings_store --noinput \
	temba.channels.types.wuzapi.tests \
	temba.utils.tests.test_url_tags \
	temba.utils.dynamo.tests \
	temba.mailroom.tests.test_event \
	temba.contacts.tests.test_contact \
	temba.airtime.tests.test_airtimecrudl \
	temba.archives.management.commands.tests \
	temba.utils.management.commands.tests || status=1
exit $status
