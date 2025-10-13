#!/bin/bash
# Simple script to test your webhook directly with a mock notification
# This bypasses Apple and directly tests your Cloud Function

echo "🧪 Testing Webhook Directly"
echo "=========================="
echo ""
echo "📤 Sending mock notification to your webhook..."
echo ""

# Your webhook URL
WEBHOOK_URL="https://us-central1-finance-tracker-pro1.cloudfunctions.net/appStoreWebhook"

# Mock Apple notification payload (simplified for testing)
PAYLOAD='{
  "notificationType": "TEST",
  "subtype": "INITIAL_BUY",
  "notificationUUID": "test-'$(date +%s)'",
  "data": {
    "appAppleId": 6752525814,
    "bundleId": "com.example.financetracker",
    "bundleVersion": "1.0",
    "environment": "Sandbox"
  },
  "version": "2.0",
  "signedDate": '$(date +%s)'000'
}'

# Send POST request
RESPONSE=$(curl -s -w "\nHTTP_STATUS:%{http_code}" -X POST \
  "$WEBHOOK_URL" \
  -H "Content-Type: application/json" \
  -d "$PAYLOAD")

# Extract status
HTTP_STATUS=$(echo "$RESPONSE" | grep "HTTP_STATUS" | cut -d: -f2)
BODY=$(echo "$RESPONSE" | sed '/HTTP_STATUS/d')

echo "Response Status: $HTTP_STATUS"
echo "Response Body: $BODY"
echo ""

if [ "$HTTP_STATUS" = "200" ] || [ "$HTTP_STATUS" = "400" ]; then
    echo "✅ Webhook is responding!"
    echo ""
    echo "🔍 Check Firebase Console → Functions → Logs"
    echo "   https://console.firebase.google.com/project/finance-tracker-pro1/functions/logs"
    echo ""
    echo "   OR run: firebase functions:log --only appStoreWebhook"
    echo ""
    echo "Note: You may see an error about 'Missing signedPayload' - that's expected"
    echo "      The important thing is the webhook responds."
else
    echo "❌ Unexpected status: $HTTP_STATUS"
    echo "Check Firebase Functions logs for errors."
fi
