import admin from 'firebase-admin';

let cachedApp = null;
let cachedMessaging = null;
let initializationAttempted = false;
let initializationError = null;
let testMessagingOverride = null;

/**
 * Parse Firebase Admin service-account credentials from process environment without
 * throwing on missing local credentials.
 */
export const parseServiceAccountFromEnv = (env = process.env) => {
  const rawJson = typeof env?.FIREBASE_SERVICE_ACCOUNT_JSON === 'string'
    ? env.FIREBASE_SERVICE_ACCOUNT_JSON.trim()
    : '';
  if (rawJson) {
    const parsed = JSON.parse(rawJson);
    return normalizeServiceAccount(parsed);
  }

  const rawBase64 = typeof env?.FIREBASE_SERVICE_ACCOUNT_BASE64 === 'string'
    ? env.FIREBASE_SERVICE_ACCOUNT_BASE64.trim()
    : '';
  if (rawBase64) {
    const decoded = Buffer.from(rawBase64, 'base64').toString('utf8');
    const parsed = JSON.parse(decoded);
    return normalizeServiceAccount(parsed);
  }

  const projectId = typeof env?.FIREBASE_PROJECT_ID === 'string' ? env.FIREBASE_PROJECT_ID.trim() : '';
  const clientEmail = typeof env?.FIREBASE_CLIENT_EMAIL === 'string' ? env.FIREBASE_CLIENT_EMAIL.trim() : '';
  const privateKey = typeof env?.FIREBASE_PRIVATE_KEY === 'string' ? env.FIREBASE_PRIVATE_KEY : '';

  if (projectId && clientEmail && privateKey) {
    return normalizeServiceAccount({
      project_id: projectId,
      client_email: clientEmail,
      private_key: privateKey
    });
  }

  return null;
};

const normalizeServiceAccount = (sa) => {
  if (!sa || typeof sa !== 'object') {
    throw new Error('Service account payload must be a JSON object.');
  }
  const projectId = String(sa.project_id || sa.projectId || '').trim();
  const clientEmail = String(sa.client_email || sa.clientEmail || '').trim();
  const privateKey = String(sa.private_key || sa.privateKey || '').replace(/\\n/g, '\n').trim();

  if (!projectId || !clientEmail || !privateKey) {
    throw new Error('Firebase service account is missing project_id, client_email, or private_key.');
  }

  return {
    type: sa.type || 'service_account',
    project_id: projectId,
    private_key_id: sa.private_key_id || undefined,
    private_key: privateKey,
    client_email: clientEmail,
    client_id: sa.client_id || undefined,
    token_uri: sa.token_uri || 'https://oauth2.googleapis.com/token'
  };
};

const ensureInitialized = () => {
  if (testMessagingOverride) {
    return testMessagingOverride;
  }
  if (cachedMessaging) {
    return cachedMessaging;
  }
  if (initializationAttempted && initializationError) {
    return null;
  }

  initializationAttempted = true;
  initializationError = null;

  try {
    if (admin.apps.length > 0) {
      cachedApp = admin.app();
      cachedMessaging = cachedApp.messaging();
      return cachedMessaging;
    }

    const serviceAccount = parseServiceAccountFromEnv(process.env);
    if (serviceAccount) {
      cachedApp = admin.initializeApp({
        credential: admin.credential.cert(serviceAccount),
        projectId: serviceAccount.project_id
      });
      cachedMessaging = cachedApp.messaging();
      console.log(`🔔 Firebase Admin SDK initialized for project "${serviceAccount.project_id}".`);
      return cachedMessaging;
    }

    if (process.env.GOOGLE_APPLICATION_CREDENTIALS) {
      cachedApp = admin.initializeApp({
        credential: admin.credential.applicationDefault()
      });
      cachedMessaging = cachedApp.messaging();
      console.log('🔔 Firebase Admin SDK initialized via GOOGLE_APPLICATION_CREDENTIALS.');
      return cachedMessaging;
    }

    initializationError = 'Firebase Admin credentials not configured.';
    return null;
  } catch (error) {
    initializationError = error.message || 'Failed to initialize Firebase Admin SDK.';
    console.warn(`⚠️ Firebase Admin SDK initialization skipped: ${initializationError}`);
    return null;
  }
};

export const getFirebaseMessaging = () => ensureInitialized();

export const isFirebaseAdminConfigured = () => Boolean(getFirebaseMessaging());

/**
 * Return safe diagnostic metadata (never exposing private keys, emails, or tokens).
 */
export const getFirebaseAdminStatus = () => {
  const configured = isFirebaseAdminConfigured();
  return {
    configured,
    mode: testMessagingOverride
      ? 'test_override'
      : configured
          ? 'firebase_admin_sdk'
          : 'unconfigured',
    detail: configured
      ? 'Push delivery ready.'
      : (initializationError || 'Set FIREBASE_SERVICE_ACCOUNT_JSON on the backend to enable push delivery.')
  };
};

export const _setMessagingAdapterForTest = (adapter) => {
  testMessagingOverride = adapter;
};

export const _resetFirebaseAdminForTest = () => {
  testMessagingOverride = null;
  cachedApp = null;
  cachedMessaging = null;
  initializationAttempted = false;
  initializationError = null;
};
