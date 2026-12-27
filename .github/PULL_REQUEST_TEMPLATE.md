## Summary

<!-- What changed and why. Link the related issue. -->

## Checklist

- [ ] CI jobs `shared` and `ios` are green
- [ ] User-facing copy follows `docs/brand/messaging.md` (practice, take, reference, With reference, Words, Listen & Repeat, Speak Along)
- [ ] Website: `node scripts/check-website.mjs` and `node scripts/build-website.mjs` when `website/` changes (not part of CI)
- [ ] iPhone UI changes: check light and dark mode and large Dynamic Type sizes
- [ ] No secrets or personal recordings. UI reference stays in `docs/screenshots/`

## Soft gate

Wait for green `shared` and `ios` before merge.
