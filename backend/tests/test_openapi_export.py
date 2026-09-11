import json

from fasol_api.openapi_export import render


def test_exported_openapi_documents_the_sync_push_endpoint():
    doc = json.loads(render())
    assert "post" in doc["paths"]["/v1/sync/push"]
