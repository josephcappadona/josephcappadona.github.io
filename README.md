# Joseph Cappadona's website

Plain HTML and CSS. No Ruby, Node, Python, package manager, or build step is needed.

## Preview on Windows

From this folder, run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\preview.ps1
```

Open http://127.0.0.1:4000. The preview uses only Windows PowerShell and built-in
.NET, listens on your computer only, and refreshes the browser when files change.
Press Ctrl+C to stop. Use `-Port 4001` after the script name for another port.
The preview must stay running while you view the site.

## Editing

- `index.html`: homepage and biography.
- `assets/css/style.css`: shared styles, including the original dark theme.
- `assets/img/` contains the homepage portrait.

Edit HTML or CSS directly, save, and view the changes. The homepage is the only public page.
The preview server exposes only the public page folders and files listed at the
top of `preview.ps1`; add new top-level page folders there when needed.

## Publishing

The root is ready for GitHub Pages static hosting. `.nojekyll` disables Jekyll
when publishing from a branch. `CNAME` preserves jcappadona.com. No compilation is
needed: commit and push the site files when ready. Previewing never pushes or
publishes. Existing GitHub Pages settings have not been changed.

The ignored `vendor/` and `_site/` folders from the old local setup are no longer
used. The previously installed Ruby is also no longer required by this project.
