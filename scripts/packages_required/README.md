# Package lists

Regenerated from a live Arch/Omarchy system (explicit packages only).

- `pkglist.essential.txt` — every explicit repo package (this is the "restore
  everything" list; `install_packages.sh --essential` installs it).
- `explicit-aur.txt` — explicit foreign/AUR packages.
- `explicit-pacman.txt` — copy of the repo list, used by the script to classify.

Notes:

- Hardware-specific packages are filtered out (currently `amd-ucode`,
  `vulkan-radeon` — this repo was exported from an AMD laptop).
  On the Surface Pro 7, add:
  `sudo pacman -S --needed intel-ucode vulkan-intel`
- The category lists (`pkglist.addons.txt`, `pkglist.dev.txt`,
  `pkglist.good-to-have.txt`) are legacy and may be re-curated later;
  `--all` unions them with `essential`.

Refresh with:

    pacman -Qqen > pkglist.essential.txt
    pacman -Qqem > explicit-aur.txt
    cp pkglist.essential.txt explicit-pacman.txt
