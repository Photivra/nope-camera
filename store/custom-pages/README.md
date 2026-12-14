# Custom product pages

Two App Store custom product pages for 1.1.0 (`docs/design/marketing-1.1.md`, section 11): one
that leads with privacy and one that leads with signing. Each page shows the default page's name,
subtitle, description, icon and What's New; it has its own promotional text, its own screenshots,
and the keywords assigned to it, so that App Store search shows it for those words in place of
the default page.

| Folder | Page name in App Store Connect | Keywords assigned | Product page ID |
|---|---|---|---|
| `privacy-first/` | Privacy first | `privacy`, `metadata`, `exif`, `offline` | Not created yet |
| `signing-first/` | Signing first | `c2pa`, `content credentials` | Not created yet |

Each folder holds `en-US/promotional_text.txt`, `en-US/keywords.txt` and, once they are
composed, `screenshots/en-US/<placement group>/` in the layout of `store/screenshots/`.

- **Who publishes:** the maintainer creates and submits both pages by hand in App Store Connect,
  after 1.1.0 is the version on the store, privacy first and then signing first
  (`docs/RELEASING.md`, "Custom product pages"). The `store page` workflow publishes the default
  page only.
- **The product page ID:** when a page exists, App Store Connect shows its ID; record it in the
  table above, so that the page's address (the default page's address with the ID added) can be
  rebuilt from the repository.
- **No deep link:** both pages leave the deep link empty. The app registers no address that opens
  a screen.
- **Checks:** `scripts/check-store.sh` checks each folder like the default page (promotional text
  at most 170 characters, screenshots of a size their group accepts, at most 10 for each group),
  and that each assigned keyword is in `store/metadata/en-US/keywords.txt` and assigned to one
  page only.
- **Claims:** both pages rest on the default page's description and claim table
  (`docs/store/README.md`). A page says nothing the default page doesn't; it changes the order.
  "Cryptographically" in the signing-first text rests on the Honesty wording review of 1.1.0
  (claim C21).

Every file here is a draft that needs human review, as the files of `store/metadata/` are.
