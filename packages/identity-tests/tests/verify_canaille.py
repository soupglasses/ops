# SPDX-FileCopyrightText: 2026 Sofie Finnes <sofie+git@finnes.dev>
# SPDX-License-Identifier: MIT

"""Check Canaille compatibility with provider-provisioned LDAP identities."""

import base64
import os
import sys

import ldap

from canaille import create_app
from canaille.oidc.provider import query_client

app = create_app(
    config={
        "TESTING": True,
        "SECRET_KEY": "disposable-fixture-signing-key",
        "SERVER_NAME": "auth.example.test",
        "CANAILLE": {"DATABASE": "ldap"},
        "CANAILLE_OIDC": {},
        "CANAILLE_LDAP": {
            "URI": os.environ["LDAP_TEST_URI"],
            "ROOT_DN": "dc=example,dc=test",
            "BIND_DN": "cn=admin,dc=example,dc=test",
            "BIND_PW": "disposable-local-fixture-only",
            "USER_BASE": "ou=users,dc=example,dc=test",
            "GROUP_BASE": "ou=groups,dc=example,dc=test",
        },
    },
    init_backend=False,
)

if group_name := os.environ.get("LDAP_TEST_GROUP"):
    from canaille.app import models

    with app.test_request_context(), app.backend.session():
        group = app.backend.get(models.Group, display_name=group_name)
        sentinel_dn = os.environ["LDAP_TEST_SENTINEL_DN"]
        sentinel = app.backend.get(models.User, sentinel_dn)
        human = app.backend.get(models.User, user_name="alice")
        assert group is not None and sentinel is not None and human is not None
        assert sentinel.dn == sentinel_dn, "Canaille changed the placeholder DN"
        assert sentinel.locked, "Canaille does not recognize the disabled placeholder"
        assert not sentinel.has_password(), "The placeholder has a password"
        for password in ("", "disposable-invalid-placeholder-password"):
            connection = ldap.initialize(os.environ["LDAP_TEST_URI"])
            try:
                connection.simple_bind_s(sentinel_dn, password)
            except (ldap.INVALID_CREDENTIALS, ldap.UNWILLING_TO_PERFORM):
                pass
            else:
                raise AssertionError("The placeholder accepted an LDAP bind")
            finally:
                connection.unbind_s()
        group.members = [sentinel, human]
        group.owners = [human]
        app.backend.save(group)
        app.backend.reload(group)
        assert set(group.members) == {sentinel, human}
        assert group.owners == [human]
        group.members = [sentinel]
        group.owners = []
        app.backend.save(group)
        app.backend.reload(group)
        assert group.members == [sentinel]
        assert not group.owners
    print("Canaille adds and removes the last human member while retaining the sentinel")
    sys.exit(0)

if (allowed_users := os.environ.get("LDAP_TEST_ALLOWED_USERS")) is not None:
    from canaille.app import models

    with app.test_request_context(), app.backend.session():
        client = query_client("immich")
        users = [app.backend.get(models.User, user_name=name) for name in ("alice", "bob")]
        usable = [user.user_name for user in users if client.is_usable_by(user)]
        assert ",".join(usable) == allowed_users, usable
    sys.exit(0)

secret = os.environ.get("LDAP_TEST_CLIENT_SECRET", "fixture-client-secret-2")
with app.test_request_context():
    with app.backend.session():
        client = query_client("immich")
        assert client is not None, "Canaille did not find the provider-created client"
        assert client.client_id == "immich"
        assert client.check_client_secret(secret)
        assert client.check_redirect_uri("https://immich.example.test/auth/login")
        assert not client.check_redirect_uri("https://wrong.example.test/callback")
        assert set(client.scope) == {"openid", "profile", "email"}
        assert client.audience[0].client_id == "immich"

credentials = base64.b64encode(f"immich:{secret}".encode()).decode()
response = app.test_client().post(
    "/oauth/token",
    base_url="https://auth.example.test",
    headers={"Authorization": f"Basic {credentials}"},
    data={
        "grant_type": "authorization_code",
        "code": "nonexistent-fixture-code",
        "redirect_uri": "https://immich.example.test/auth/login",
    },
)
assert response.status_code == 400 and response.json["error"] == "invalid_grant", (
    "Canaille did not accept client authentication before checking the grant",
    response.status_code,
    response.json.get("error"),
)
print("Canaille recognizes the LDAP client, redirect, scopes, audience, and rotated credentials")
