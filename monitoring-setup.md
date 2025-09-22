# 🔍 Promotional Flow Monitoring Setup

This document describes how to set up monitoring and alerts for the promotional flow.

## 📊 Cloud Logging Metrics

The following structured metrics are logged by Firebase Functions:

### **Promo Code Validation Metrics:**
- `promo_validation_success` - Successful promo code validations
- `promo_validation_invalid` - Invalid promo code attempts  
- `promo_validation_error` - Promo validation errors/exceptions

### **Purchase & Premium Grant Metrics:**
- `promo_transaction_detected` - Promotional transactions identified
- `premium_grant_success` - Successful premium entitlement grants

### **Welcome Gifts Metrics:**
- `welcome_creation_success` - Successful welcome gift creation
- `welcome_creation_failure` - Failed welcome gift creation attempts

## 🚨 Recommended Alerts

### **1. Welcome Gift Creation Failures**
```
metric: "welcome_creation_failure"
threshold: > 5 failures in 10 minutes
severity: HIGH
action: Page on-call engineer
```

### **2. Promo Validation Error Spike**
```
metric: "promo_validation_error" 
threshold: > 10 errors in 5 minutes
severity: MEDIUM
action: Slack notification
```

### **3. Premium Grant Failures**
```
metric: "premium_grant_success"
threshold: < 90% success rate over 30 minutes
severity: HIGH
action: Page on-call engineer
```

## 🔧 Setting Up Alerts in Google Cloud Console

1. **Go to Cloud Logging**: https://console.cloud.google.com/logs
2. **Create Log-based Metrics**:
   - Navigate to "Logs-based Metrics"
   - Click "Create Metric"
   - Use filter: `jsonPayload.metric="welcome_creation_failure"`
   - Name: `welcome_creation_failures`
   - Metric Type: Counter

3. **Create Alerting Policies**:
   - Navigate to "Monitoring" > "Alerting"
   - Click "Create Policy"
   - Add condition based on the log metric
   - Set thresholds as recommended above

## 📈 Dashboards

Create a custom dashboard with these widgets:

### **Promotional Flow Health**
- Success rate of promo validations (last 24h)
- Welcome gift creation success rate (last 24h)  
- Premium grant success rate (last 24h)

### **Error Tracking**
- Welcome creation failures over time
- Promo validation errors over time
- Top error messages (last 7 days)

### **User Journey Funnel**
- Promo codes entered → validated → subscribed → premium granted → gifts created

## 🔍 Debugging with Correlation IDs

All logs include correlation IDs. To trace a user's complete journey:

```
# Search Cloud Logging with:
jsonPayload.correlationId="promo_1234567890_abc123"
```

This will show the complete flow from promo entry to gift creation.

## 📧 Alert Notification Channels

Configure these notification channels:
- **Slack**: #alerts-promotional-flow
- **Email**: engineering-team@company.com  
- **PagerDuty**: For HIGH severity alerts

## 🧪 Testing Alerts

To test alert configuration:
1. Temporarily lower thresholds
2. Trigger test failures in staging
3. Verify alerts fire correctly
4. Reset thresholds to production values
