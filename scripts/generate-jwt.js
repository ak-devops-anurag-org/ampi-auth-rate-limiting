#!/usr/bin/env node
"use strict";

const fs = require("fs");
const path = require("path");
const jwt = require("jsonwebtoken");

const DEFAULT_ISSUER = "https://apim-poc.local";
const DEFAULT_AUDIENCE = "apim-poc-api";

function parseSimpleTfvars(filePath) {
  if (!fs.existsSync(filePath)) {
    return {};
  }

  const content = fs.readFileSync(filePath, "utf8");
  const values = {};

  for (const rawLine of content.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith("#") || line.startsWith("//")) {
      continue;
    }
    const match = line.match(/^([a-zA-Z0-9_]+)\s*=\s*"([^"]*)"/);
    if (match) {
      values[match[1]] = match[2];
    }
  }

  return values;
}

function parseCliArgs(argv) {
  const args = {};
  for (let i = 0; i < argv.length; i += 1) {
    const token = argv[i];
    if (token === "--info") {
      args.info = true;
      continue;
    }
    if (token.startsWith("--") && i + 1 < argv.length) {
      args[token.slice(2)] = argv[i + 1];
      i += 1;
    }
  }
  return args;
}

function main() {
  const cli = parseCliArgs(process.argv.slice(2));
  const tfvarsPath = path.resolve(__dirname, "..", "terraform", "terraform.tfvars");
  const tfvars = parseSimpleTfvars(tfvarsPath);

  const signingKeyBase64 =
    cli.key || process.env.JWT_SIGNING_KEY_BASE64 || tfvars.jwt_signing_key_base64;

  if (!signingKeyBase64) {
    console.error(
      "Missing JWT signing key. Set JWT_SIGNING_KEY_BASE64 or define jwt_signing_key_base64 in terraform/terraform.tfvars."
    );
    process.exit(1);
  }

  // Azure APIM <validate-jwt><issuer-signing-keys><key>...</key> expects the raw
  // decoded bytes of the Base64 secret for HS256 HMAC verification.
  const secretBytes = Buffer.from(signingKeyBase64.trim(), "base64");
  if (secretBytes.length < 16) {
    console.error(
      "Decoded jwt_signing_key_base64 must be at least 16 bytes (32 bytes / 256-bit recommended for HS256)."
    );
    process.exit(1);
  }

  const issuer = cli.issuer || process.env.JWT_ISSUER || tfvars.jwt_issuer || DEFAULT_ISSUER;
  const audience =
    cli.audience !== undefined
      ? cli.audience
      : process.env.JWT_AUDIENCE !== undefined
        ? process.env.JWT_AUDIENCE
        : tfvars.jwt_audience !== undefined
          ? tfvars.jwt_audience
          : DEFAULT_AUDIENCE;

  const subject = cli.subject || process.env.JWT_SUBJECT || "user-alice";
  const role = cli.role || process.env.JWT_ROLE || "admin";
  const expiresIn = cli["expires-in"] || process.env.JWT_EXPIRES_IN || "1h";

  const payload = {
    role,
    scope: "orders:read orders:write analytics:read",
  };

  const signOptions = {
    algorithm: "HS256",
    issuer,
    subject,
    expiresIn,
  };

  if (audience) {
    signOptions.audience = audience;
  }

  const token = jwt.sign(payload, secretBytes, signOptions);

  if (cli.info) {
    const decoded = jwt.decode(token, { complete: true });
    console.error("Generated JWT metadata:", JSON.stringify(decoded, null, 2));
  }

  // Output only the raw JWT to stdout so callers can do:
  //   export JWT_TOKEN=$(node scripts/generate-jwt.js)
  process.stdout.write(`${token}\n`);
}

main();
