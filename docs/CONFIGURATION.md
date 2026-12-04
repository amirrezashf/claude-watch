# Configuration reference

Claude Watch reads environment variables only at startup. Invalid values cause
the entry point to stop with a configuration error; no configuration file is
loaded and no setting is persisted. These settings tune observation and
diagnostic behavior. They do not enable network enforcement, DNS-leak proof,
application-flow proof, public-IP probing, or quality probing in the current
release.

## Common timing and route settings

| Variable | Default | Constraints / effect |
| --- | --- | --- |
| `CLAUDE_WATCH_REFRESH_SECONDS` | `2` | Positive seconds between monitor refreshes. |
| `CLAUDE_WATCH_OBSERVATION_FRESH_MS` | `5000` | Positive freshness window for network observations. |
| `CLAUDE_WATCH_NETWORK_RECONCILIATION_MS` | `5000` | 1000–300000 ms; at least one refresh interval. |
| `CLAUDE_WATCH_NETWORK_EVENT_DEBOUNCE_MS` | `250` | Non-negative and no larger than reconciliation interval. |
| `CLAUDE_WATCH_VPN_INTERFACE` | unset | macOS: explicitly select one tunnel interface when candidates are ambiguous. |
| `CLAUDE_WATCH_VPN_INTERFACE_INDEX` | unset | Windows: explicitly select one tunnel interface index when candidates are ambiguous. |
| `CLAUDE_WATCH_IPV6_POLICY` | `required` | macOS accepts `required` or `disabled`; `required` needs IPv6 default-route evidence. |
| `CLAUDE_WATCH_ROUTE_DESTINATIONS_IPV4` | `1.1.1.1,8.8.8.8` | macOS route-observation destinations. |
| `CLAUDE_WATCH_ROUTE_DESTINATIONS_IPV6` | `2606:4700:4700::1111,2001:4860:4860::8888` | macOS IPv6 route-observation destinations. |
| `CLAUDE_WATCH_MACOS_EVENT_MONITOR` | `auto` | macOS only: `auto` compiles/starts the unprivileged lifecycle observer; `disabled` leaves periodic reconciliation. |

## Connectivity diagnostics

These macOS-only diagnostics run only after fresh verified route evidence. A
successful diagnostic is not a VPN, traffic-path, DNS-leak, or enforcement
claim.

| Variable | macOS default | Windows default | Constraints / effect |
| --- | --- | --- | --- |
| `CLAUDE_WATCH_DIAGNOSTIC_INTERVAL_MS` | `30000` | `30000` | Positive milliseconds between starts. |
| `CLAUDE_WATCH_DIAGNOSTIC_TIMEOUT_MS` | `5000` | `2000` | Positive overall budget. |
| `CLAUDE_WATCH_DIAGNOSTIC_PROBE_TIMEOUT_MS` | `1000` | not separately configured | macOS: positive and no larger than overall budget. |
| `CLAUDE_WATCH_HTTPS_PROBES` | `clients3.google.com|/generate_204|204,www.cloudflare.com|/cdn-cgi/trace|200` | not used | macOS: comma-separated `host|path|expected-status` entries accepted by the validator. |

## Public-IP and quality settings

`enabled` is a validated input, not an enablement guarantee. Both capabilities
remain `UNAVAILABLE` without a fresh verified route and a product-owned
`ENFORCED` adapter, which this repository does not provide. Consequently the
current monitor starts no public-IP or ICMP worker.

| Variable | Default | Constraints / effect |
| --- | --- | --- |
| `CLAUDE_WATCH_PUBLIC_IP_MONITORING` | `disabled` | `disabled` or `enabled`; active work remains gated. |
| `CLAUDE_WATCH_PUBLIC_IP_INTERVAL_MS` | `300000` | At least 30000 ms. |
| `CLAUDE_WATCH_PUBLIC_IP_TIMEOUT_MS` | `3000` | Positive and no larger than interval. |
| `CLAUDE_WATCH_PUBLIC_IP_RETRY_LIMIT` | `1` | 0–3. |
| `CLAUDE_WATCH_PUBLIC_IPV4_ENDPOINTS` | `https://api.ipify.org` | One to three safe HTTPS host URLs. |
| `CLAUDE_WATCH_PUBLIC_IPV6_ENDPOINTS` | `https://api6.ipify.org` | One to three safe HTTPS host URLs. |
| `CLAUDE_WATCH_QUALITY_MONITORING` | `disabled` | `disabled` or `enabled`; active work remains gated. |
| `CLAUDE_WATCH_QUALITY_INTERVAL_MS` | `30000` | At least 30000 ms. |
| `CLAUDE_WATCH_QUALITY_TIMEOUT_MS` | `5000` | Positive and no larger than interval. |
| `CLAUDE_WATCH_QUALITY_PROBE_TIMEOUT_MS` | `1000` | Positive and no larger than quality timeout. |
| `CLAUDE_WATCH_QUALITY_SAMPLE_COUNT` | `4` | 3–10. |
| `CLAUDE_WATCH_QUALITY_MINIMUM_SAMPLES` | `3` | 3–sample count. |
| `CLAUDE_WATCH_QUALITY_IPV4_DESTINATION` | `1.1.1.1` | Global IPv4 literal accepted by the validator. |
| `CLAUDE_WATCH_QUALITY_IPV6_DESTINATION` | `2606:4700:4700::1111` | Global IPv6 literal accepted by the validator. |
| `CLAUDE_WATCH_QUALITY_GOOD_RTT_MS` / `FAIR_RTT_MS` | `100` / `200` | Non-negative; good must not exceed fair. |
| `CLAUDE_WATCH_QUALITY_GOOD_JITTER_MS` / `FAIR_JITTER_MS` | `40` / `80` | Non-negative; good must not exceed fair. |
| `CLAUDE_WATCH_QUALITY_GOOD_LOSS_PERCENT` / `FAIR_LOSS_PERCENT` | `5` / `20` | Non-negative; good must not exceed fair. |

For example, choose a specific macOS tunnel only when you have independently
identified it:

```bash
CLAUDE_WATCH_VPN_INTERFACE=utun4 ./claude-watch.sh --no-timezone
```

This selection is route evidence only. It does not create a tunnel, change a
route, or prove that Claude traffic uses that interface.

---

<div dir="rtl">

## فارسی

تنظیمات Claude Watch فقط هنگام startup از environment خوانده می‌شوند. مقدار نامعتبر باعث توقف با configuration error می‌شود؛ فایل پیکربندی یا state پایدار وجود ندارد. هیچ‌یک از این متغیرها network enforcement، DNS-leak proof، application-flow proof، public-IP probe یا quality probe را فعال نمی‌کند.

### زمان‌بندی و مسیر

`CLAUDE_WATCH_REFRESH_SECONDS=2`، `CLAUDE_WATCH_OBSERVATION_FRESH_MS=5000`، `CLAUDE_WATCH_NETWORK_RECONCILIATION_MS=5000` و `CLAUDE_WATCH_NETWORK_EVENT_DEBOUNCE_MS=250` مقادیر پیش‌فرض‌اند. reconciliation باید بین 1000 تا 300000 میلی‌ثانیه و حداقل یک refresh باشد؛ debounce نامنفی و حداکثر reconciliation است. macOS با `CLAUDE_WATCH_VPN_INTERFACE` و Windows با `CLAUDE_WATCH_VPN_INTERFACE_INDEX` فقط ابهام چند tunnel را رفع می‌کنند. `CLAUDE_WATCH_IPV6_POLICY=required` در macOS به شاهد IPv6 default route نیاز دارد و فقط `required` یا `disabled` معتبر است.

### diagnostic، Public IP و quality

diagnostic macOS فقط پس از route تازه و `VERIFIED` اجرا می‌شود و با interval پیش‌فرض 30000 و timeout پیش‌فرض 5000 میلی‌ثانیه محدود است؛ diagnostic موفق نه VPN است، نه traffic-path، نه DNS-leak و نه protection proof. فهرست probe پیش‌فرض شامل `clients3.google.com|/generate_204|204` و `www.cloudflare.com|/cdn-cgi/trace|200` است.

`CLAUDE_WATCH_PUBLIC_IP_MONITORING` و `CLAUDE_WATCH_QUALITY_MONITORING` پیش‌فرض `disabled` دارند. مقدار `enabled` فقط syntax معتبر است؛ تا زمانی که route تازه و adapter واقعی `ENFORCED` وجود نداشته باشد، worker فعال شروع نمی‌شود. Public-IP interval حداقل 30000، retry بین 0 تا 3 و endpointها حداکثر سه HTTPS host امن هستند. quality interval حداقل 30000، sample count بین 3 تا 10 و minimum sample بین 3 تا sample count است. thresholdهای GOOD نباید از FAIR بزرگ‌تر باشند.

نمونهٔ `CLAUDE_WATCH_VPN_INTERFACE=utun4 ./claude-watch.sh --no-timezone` فقط tunnel مستقلِ از پیش شناسایی‌شده را انتخاب می‌کند؛ tunnel نمی‌سازد، route را تغییر نمی‌دهد و ترافیک Claude را اثبات نمی‌کند.

</div>
