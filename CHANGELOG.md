# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.0.0] - 2026-12-04

### Added
- The rest of the Organization API: workspaces, lanes, tracks, email usage and stats, webhooks (with signing secrets), bounces, unsubscribes, API keys, the domain fleet radar, queue depth, and Google Postmaster domain stats and compliance reports
- `MailSettings` `skip_suppressions`, to send to addresses on the workspace's suppression lists
- `Domain#dns_records`: the DNS records a domain needs, each with its status after `verify_domain`
- `Laneful::DropReason` constants for the `reason` of drop events

### Changed
- **Breaking:** organization methods (domains, unsubscribe groups, analytics and everything added above) moved from `Laneful::Client` to the new `Laneful::OrgClient`, which defaults to `https://api.laneful.net`. The sending API and the organization API are on different hosts and take different API keys (`send_only` and `api_only`; only `full_access` works with both), so one client could not call both. `Laneful::Client` keeps sending. Replace `Laneful::Client.new('https://api.laneful.net', key)` with `Laneful::OrgClient.new(key)`
- Documented `verify_domain`'s 400, 429 and 503 errors, sandbox mode skipping email and API key validation, `return_message_ids` needing one recipient per email, and retrying a 408 with the same idempotency key
- `Laneful::OrgClient` documents `read_only` keys, which can only call the methods that read

### Fixed
- `ApiException#error_message` now reads the organization API's `{"message": ...}` error bodies (request validation and unknown routes) instead of reporting "Unknown API error", and gives a failed lane creation's error code and message together
- A 404 with an API error body (for example "Workspace not found") raises `ApiException` with that message; only a 404 without one still raises `HttpException` suggesting a wrong base URL

## [1.3.1] - 2026-10-26

### Fixed
- `webhook_data` key (50) and value (100) limits are now counted in UTF-8 bytes, as the send API counts them; non-ASCII data that passed the old character count got a 400 from the API

## [1.3.0] - 2026-10-14

### Added
- `MailSettings` `idempotency_key` for duplicate send protection (1 to 36 bytes)
- `examples/src/webhook_receiver_example.rb`, a runnable HTTP webhook receiver

### Fixed
- `parse_webhook_payload` rejected every real `request` event, because it required `lane_id` to be a UUID and `request` events have an empty `lane_id`; any `lane_id` is now accepted
- `parse_webhook_payload` rejected the whole payload when it contained an unknown event type; such events are now kept

## [1.2.0] - 2026-09-10

### Added
- `from_header` on emails and request-level `MailSettings` (`sandbox_mode`, `return_message_ids`)
- `unsubscribe_group_id` and `unsubscribe_group_name` on tracking settings
- Organization APIs on the same client: unsubscribe groups, domains, and deliverability analytics
- Webhook event type `request`
- Optional attachment `inline_id`
- Examples for mail settings, domains, unsubscribe groups, and analytics

### Changed
- User-Agent is now `laneful-ruby/1.2.0` (derived from `Laneful::VERSION`)
- `webhook_data` is limited to 20 keys
- HTTP requests are instance-scoped so send and org clients can be used together

## [1.1.0] - 2024-12-19

### Added
- **Enhanced Webhook Support**: Complete webhook handling functionality matching PHP and Java implementations
- **Signature Prefix Support**: Added support for `sha256=` prefix in webhook signatures
- **Payload Parsing**: New `parse_webhook_payload()` method for comprehensive webhook payload parsing
- **Batch Mode Support**: Support for both single event and batch mode webhook payloads
- **Event Type Validation**: Validation against all documented event types (delivery, open, click, drop, spam_complaint, unsubscribe, bounce)
- **Field Validation**: Email format, UUID format, and timestamp validation for webhook events
- **Header Extraction**: New `extract_signature_from_headers()` method with support for multiple header formats
- **Signature Header Name**: New `signature_header_name()` method for getting the correct header name
- **Enhanced Security**: Constant-time string comparison to prevent timing attacks
- **Comprehensive Documentation**: Full YARD documentation for all webhook methods
- **Complete Test Suite**: 33 comprehensive tests covering all webhook functionality
- **Webhook Example**: Full Sinatra-based webhook server example with all event handlers

### Enhanced
- **WebhookVerifier Class**: Expanded from 3 methods to 8 methods with full functionality
- **Error Handling**: More specific error messages and comprehensive validation
- **Backward Compatibility**: All existing functionality remains unchanged

### Technical Details
- Added support for `x-webhook-signature`, `X_WEBHOOK_SIGNATURE`, and `HTTP_X_WEBHOOK_SIGNATURE` header formats
- Implemented validation for required fields: `event`, `email`, `lane_id`, `message_id`, `timestamp`
- Added support for optional fields: `metadata`, `tag`, `url`, `is_hard`, `text`, `reason`, `unsubscribe_group_id`, `client_device`, `client_os`, `client_ip`
- Enhanced `generate_signature()` method with optional prefix support

## [1.0.1] - Previous Release

### Added
- Initial release with basic webhook signature verification
- Core email sending functionality
- Basic client implementation

---

For more information about webhook implementation, see the [webhook example](examples/webhook_example.rb).
