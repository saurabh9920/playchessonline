import jwt from 'jsonwebtoken';
import { CONFIG } from '../config.js';

const GOOGLE_CERTS_URL =
  'https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com';

let cachedCerts = null;
let certsExpiresAt = 0;

function parseMaxAgeSeconds(cacheControl = '') {
  const match = String(cacheControl).match(/max-age=(\d+)/i);
  return match ? Number(match[1]) : 3600;
}

async function fetchGooglePublicCerts() {
  if (cachedCerts && Date.now() < certsExpiresAt) {
    return cachedCerts;
  }

  const res = await fetch(GOOGLE_CERTS_URL);
  if (!res.ok) {
    throw new Error(`Failed to fetch Google public certificates (HTTP ${res.status})`);
  }

  const certs = await res.json();
  const maxAge = parseMaxAgeSeconds(res.headers.get('cache-control') || '');
  cachedCerts = certs;
  certsExpiresAt = Date.now() + maxAge * 1000;
  return certs;
}

export function clearFirebaseCertCache() {
  cachedCerts = null;
  certsExpiresAt = 0;
}

/**
 * Verifies a Firebase Auth ID Token (JWT) issued by Google/Firebase Authentication.
 * Follows Firebase's third-party RS256 JWT verification spec using Google's X.509 certs.
 *
 * @param {string} idToken
 * @param {{ projectId?: string, fetchCerts?: () => Promise<Record<string, string>> }} [options]
 */
export async function verifyFirebaseIdToken(idToken, options = {}) {
  const projectId = options.projectId ?? CONFIG.FIREBASE_PROJECT_ID;
  if (!projectId) {
    throw new Error('FIREBASE_PROJECT_ID is not configured on the server');
  }
  if (!idToken || typeof idToken !== 'string') {
    throw new Error('Firebase idToken is required');
  }

  const decoded = jwt.decode(idToken, { complete: true });
  if (!decoded || typeof decoded !== 'object' || !decoded.header) {
    throw new Error('Malformed Firebase ID token');
  }

  const { alg, kid } = decoded.header;
  if (alg !== 'RS256' || !kid) {
    throw new Error('Invalid Firebase ID token header (expected RS256 with kid)');
  }

  const certsLoader = options.fetchCerts || fetchGooglePublicCerts;
  const certs = await certsLoader();
  const certPem = certs?.[kid];
  if (!certPem) {
    throw new Error('Unknown Firebase signing key ID (kid)');
  }

  const payload = jwt.verify(idToken, certPem, {
    algorithms: ['RS256'],
    audience: projectId,
    issuer: `https://securetoken.google.com/${projectId}`,
  });

  if (!payload || typeof payload !== 'object' || !payload.sub || String(payload.sub).length > 128) {
    throw new Error('Invalid Firebase ID token subject (sub)');
  }

  const nowSec = Math.floor(Date.now() / 1000);
  if (payload.auth_time && Number(payload.auth_time) > nowSec + 60) {
    throw new Error('Invalid Firebase auth_time in future');
  }

  return {
    uid: String(payload.sub),
    email: payload.email ? String(payload.email).toLowerCase() : null,
    emailVerified: Boolean(payload.email_verified),
    name: payload.name ? String(payload.name) : null,
    picture: payload.picture ? String(payload.picture) : null,
    signInProvider: payload.firebase?.sign_in_provider || 'unknown',
  };
}

