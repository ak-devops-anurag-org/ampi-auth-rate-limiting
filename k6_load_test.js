import http from 'k6/http';
import encoding from 'k6/encoding';
import { check, sleep } from 'k6';
import { Counter, Rate } from 'k6/metrics';

const RAW_BASE_URL = __ENV.APIM_BASE_URL || '';
const BASE_URL = RAW_BASE_URL.replace(/\/+$/, '');
const JWT_TOKEN = (__ENV.JWT_TOKEN || '').trim();

if (!BASE_URL) {
  throw new Error('APIM_BASE_URL environment variable is required (e.g., https://<apim-name>.azure-api.net).');
}
if (!JWT_TOKEN) {
  throw new Error('JWT_TOKEN environment variable is required (generate with: node scripts/generate-jwt.js).');
}

function buildTamperedJwt(token) {
  const parts = token.split('.');
  if (parts.length !== 3) {
    throw new Error('JWT_TOKEN must be a valid 3-segment JWT (header.payload.signature).');
  }

  // Replace the payload claim set while keeping the original header and HMAC signature
  // so APIM <validate-jwt> rejects the modified token with 401 Unauthorized.
  const tamperedPayload = encoding.b64encode(
    JSON.stringify({
      sub: 'attacker-tampered',
      role: 'superadmin',
      iss: 'https://apim-poc.local',
      aud: 'apim-poc-api',
      exp: Math.floor(Date.now() / 1000) + 3600,
    }),
    'rawurl'
  );

  return `${parts[0]}.${tamperedPayload}.${parts[2]}`;
}

const TAMPERED_JWT_TOKEN = buildTamperedJwt(JWT_TOKEN);

// Custom metrics to verify both rate limiting (200 -> 429) and edge JWT enforcement (100% 401)
const validBurst200Count = new Counter('valid_burst_200_count');
const validBurst429Count = new Counter('valid_burst_429_count');
const validBurstUnexpectedRate = new Rate('valid_burst_unexpected_rate');
const unauthorized401Rate = new Rate('unauthorized_401_rate');

export const options = {
  scenarios: {
    // Scenario 1: Burst traffic with a valid JWT exceeding APIM's 5 calls / 10s limit
    valid_jwt_burst: {
      executor: 'shared-iterations',
      exec: 'runValidJwtBurst',
      vus: 2,
      iterations: 15,
      maxDuration: '30s',
      startTime: '0s',
    },
    // Scenario 2: Concurrent unauthenticated & tampered JWT traffic blocked at APIM edge
    invalid_jwt_security: {
      executor: 'shared-iterations',
      exec: 'runInvalidJwtSecurity',
      vus: 2,
      iterations: 10,
      maxDuration: '30s',
      startTime: '0s',
    },
  },
  thresholds: {
    checks: ['rate==1'],
    valid_burst_200_count: ['count>=1'],
    valid_burst_429_count: ['count>=1'],
    valid_burst_unexpected_rate: ['rate==0'],
    unauthorized_401_rate: ['rate==1'],
  },
};

export function runValidJwtBurst() {
  const params = {
    headers: {
      Authorization: `Bearer ${JWT_TOKEN}`,
    },
    tags: { scenario: 'valid_jwt_burst' },
  };

  const res = http.get(`${BASE_URL}/api/analytics/summary`, params);

  const is200 = res.status === 200;
  const is429 = res.status === 429;

  if (is200) {
    validBurst200Count.add(1);
  } else if (is429) {
    validBurst429Count.add(1);
  }
  validBurstUnexpectedRate.add(!(is200 || is429));

  check(res, {
    'valid JWT burst returns 200 OK or 429 Too Many Requests': (r) =>
      r.status === 200 || r.status === 429,
  });

  // Brief pause keeps requests clustered inside the 10-second rate-limit window
  sleep(0.05);
}

export function runInvalidJwtSecurity() {
  const tamperedRes = http.get(`${BASE_URL}/api/orders`, {
    headers: {
      Authorization: `Bearer ${TAMPERED_JWT_TOKEN}`,
    },
    tags: { scenario: 'tampered_jwt' },
  });

  unauthorized401Rate.add(tamperedRes.status === 401);
  check(tamperedRes, {
    'tampered JWT is blocked with 401 Unauthorized': (r) => r.status === 401,
  });

  const missingRes = http.get(`${BASE_URL}/api/analytics/summary`, {
    tags: { scenario: 'missing_jwt' },
  });

  unauthorized401Rate.add(missingRes.status === 401);
  check(missingRes, {
    'missing Authorization header is blocked with 401 Unauthorized': (r) => r.status === 401,
  });

  sleep(0.1);
}

// Local usage (also works via docker run grafana/k6):
//   export APIM_BASE_URL="$(terraform -chdir=terraform output -raw apim_api_base_url)"
//   export JWT_TOKEN="$(node scripts/generate-jwt.js)"
//   k6 run k6_load_test.js
