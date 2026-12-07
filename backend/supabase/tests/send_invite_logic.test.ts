import assert from "node:assert/strict";
import test from "node:test";

import {
  buildInviteRedirect,
  classifyAuthFailure,
  invitationDeliveryBlock,
  inviteBaseFromEnv,
  isValidInviteEmail,
  normalizeInviteEmail,
  readInvitation,
} from "../functions/send-invite/logic.ts";

const validEmails = [
  "sam@farm.test",
  "Sam.Fields+crew@farm.test",
  "a@b.co",
];

const invalidEmails = [
  "",
  "   ",
  "5551234567",
  "+1 555 123 4567",
  "sam@farm",
  "sam@",
  "@farm.test",
  "sam farm@farm.test",
  "not-an-email",
  "user@domain..com",
];

test("invite emails require a dotted domain", () => {
  for (const email of validEmails) {
    assert.equal(isValidInviteEmail(email), true, email);
    assert.equal(isValidInviteEmail(`  ${email}  `), true, email);
  }
  for (const email of invalidEmails) {
    assert.equal(isValidInviteEmail(email), false, email);
  }
});

test("normalize trims and lowercases", () => {
  assert.equal(normalizeInviteEmail("  Sam@Farm.TEST "), "sam@farm.test");
});

test("APP_URL wins over INVITE_BASE_URL", () => {
  assert.equal(
    inviteBaseFromEnv({
      APP_URL: "https://app.example.com",
      INVITE_BASE_URL: "https://other.example.com",
    }),
    "https://app.example.com",
  );
  assert.equal(
    inviteBaseFromEnv({ APP_URL: "  ", INVITE_BASE_URL: "https://other.example.com" }),
    "https://other.example.com",
  );
  assert.equal(inviteBaseFromEnv({}), "");
});

test("redirect is the invite path on the public origin", () => {
  assert.equal(
    buildInviteRedirect("http://localhost:8080", "abc"),
    "http://localhost:8080/invite?token=abc",
  );
  assert.equal(
    buildInviteRedirect("http://localhost:8080/", "abc"),
    "http://localhost:8080/invite?token=abc",
  );
  assert.equal(
    buildInviteRedirect("https://app.example.com/ignored", "abc"),
    "https://app.example.com/invite?token=abc",
  );
  assert.throws(
    () => buildInviteRedirect("", "abc"),
    { message: "missing_invite_base_url" },
  );
  assert.throws(
    () => buildInviteRedirect("javascript:alert(1)", "abc"),
    { message: "invalid_invite_base_url" },
  );
});

test("delivery block rejects anything that is not a pending email invite", () => {
  const now = Date.parse("2026-06-15T15:00:00Z");
  const pending = {
    status: "pending",
    expires_at: "2026-06-20T15:00:00.000Z",
    contact_info: "sam@farm.test",
  };
  assert.equal(invitationDeliveryBlock(pending, now), null);
  assert.equal(
    invitationDeliveryBlock({ ...pending, status: "accepted" }, now),
    "invitation_not_pending",
  );
  assert.equal(
    invitationDeliveryBlock(
      { ...pending, expires_at: "2026-06-01T15:00:00.000Z" },
      now,
    ),
    "invitation_expired",
  );
  assert.equal(
    invitationDeliveryBlock({ ...pending, contact_info: "5551234567" }, now),
    "invalid_email",
  );
});

test("auth failures distinguish an existing user from a bad redirect", () => {
  assert.equal(
    classifyAuthFailure(
      422,
      '{"error_code":"email_exists","msg":"A user with this email address has already been registered"}',
    ),
    "exists",
  );
  assert.equal(
    classifyAuthFailure(400, "redirect_to is not in the list of allowed redirect URLs"),
    "redirect_not_allowed",
  );
  assert.equal(classifyAuthFailure(429, "too many"), "rate_limited");
  assert.equal(classifyAuthFailure(500, "smtp down"), "failed");
});

test("readInvitation requires the delivery columns", () => {
  assert.equal(readInvitation(null), null);
  assert.equal(readInvitation({ id: "x" }), null);
  const row = readInvitation({
    id: "id",
    business_id: "biz",
    contact_info: "sam@farm.test",
    role: "manager",
    token: "abc",
    status: "pending",
    expires_at: "2026-06-20T15:00:00.000Z",
  });
  assert.equal(row?.role, "manager");
  assert.equal(readInvitation({ ...row, token: "" }), null);
});
