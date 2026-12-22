// Runtime-config template with __PLACEHOLDERS__, for a deployment that renders
// config.js itself. The chart in this repo does not use it: it renders
// config.js from helm/templates/configmap.yaml. See
// services/nb-ui/DEVELOPMENT.md.
window.__APP_CONFIG__ = {
  API_BASE_URL: '__API_BASE_URL__',
  EXPLORER_BASE_URL: '__EXPLORER_BASE_URL__',
  AUTH_MODE: '__AUTH_MODE__',
  AUTH_TENANT_ID: '__AUTH_TENANT_ID__',
  AUTH_CLIENT_ID: '__AUTH_CLIENT_ID__',
  AUTH_AUTHORITY: '__AUTH_AUTHORITY__',
  AUTH_SCOPES: '__AUTH_SCOPES__',
  AUTH_REDIRECT_URI: '__AUTH_REDIRECT_URI__',
  AUTH_OPERATOR_ROLES: '__AUTH_OPERATOR_ROLES__',
  AUTH_TESTER_ROLES: '__AUTH_TESTER_ROLES__',
  LIVE_UPDATES: '__LIVE_UPDATES__',
};
