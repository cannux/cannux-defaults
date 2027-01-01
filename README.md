<p align="center">
  <a href="https://cannux.ca/">
    <img src="https://cannux.ca/images/Tuque.svg" alt="Tuque, the Cannux mascot" width="96">
  </a>
</p>

<h1 align="center">cannux-defaults</h1>

<p align="center">
  Metapackage defining the default Cannux desktop, apps, locales and settings.<br>
  <a href="https://cannux.ca/">cannux.ca</a> ·
  <a href="https://github.com/cannux/cannux">Main repository</a> ·
  <a href="https://cannux.ca/fr/">Français</a>
</p>

> **Status: in progress.** `cannux-settings` (Canadian time and DNS; languages, automatic updates and a firewall from 0.2.0; kernel hardening from 0.5.0) `cannux-minimal` and, from 0.7.0, `cannux-desktop` and `cannux-firmware` are in the Cannux test images. The desktop environment comes after decision 0002.

## What it is

A metapackage that pulls in what a default Cannux install includes: the desktop environment, core applications, English and French locales, and Cannux's default settings. Every package it depends on is listed here, so the contents of a Cannux install are easy to see and review.

## Packages

| Package | What it does |
| --- | --- |
Each Cannux edition is a metapackage ([decision 0008](https://github.com/cannux/cannux/blob/main/decisions/0008-cannux-editions.md)). A system's edition is the one it has installed, and it can change edition by installing another.

| Package | What it does |
| --- | --- |
| `cannux-minimal` | Metapackage: what every Cannux system includes. Cannux's `base-files`, `cannux-settings` and AppArmor. |
| `cannux-desktop` | Metapackage: the desktop edition, for desktops and laptops. `cannux-minimal`, plus the GNOME desktop ([decision 0002](https://github.com/cannux/cannux/blob/main/decisions/0002-default-desktop.md)), NetworkManager, PipeWire sound (with Bluetooth audio), power profiles, Bluetooth, printing with CUPS (driverless, over the network and USB), Firefox ESR and Chromium (with French, English and French spelling dictionaries, and privacy defaults) and Tuque's boot screen. |
| `cannux-firmware` | Metapackage: firmware for common Wi-Fi, Bluetooth, graphics and sound hardware, and CPU microcode for AMD and Intel processors ([decision 0009](https://github.com/cannux/cannux/blob/main/decisions/0009-firmware-and-microcode.md)). Most of it isn't free software; it comes from Debian's `non-free-firmware` area. `cannux-desktop` recommends it. To keep a desktop free of non-free firmware, remove it with `sudo apt purge cannux-firmware`, then `sudo apt autoremove --purge`. |
| `cannux-settings` | Cannux's default settings (see below). |

## Default settings

No file that another package ships is changed, and each setting can be overridden or turned off in `/etc`. The reasons for each choice are in decisions [0004](https://github.com/cannux/cannux/blob/main/decisions/0004-default-network-settings.md), [0005](https://github.com/cannux/cannux/blob/main/decisions/0005-baseline-system-defaults.md) and [0006](https://github.com/cannux/cannux/blob/main/decisions/0006-dns-with-networkmanager.md).

**Time.** `systemd-timesyncd` sets the clock from Canada's official time, kept by the National Research Council: `time.nrc.ca` and `time.chu.nrc.ca`. Debian's pool remains the fallback. To use other servers, put your own `NTP=` line in `/etc/systemd/timesyncd.conf.d/`.

**DNS.** `systemd-resolved` sends public names to [CIRA Canadian Shield](https://www.cira.ca/en/canadian-shield/configure/) (Protected), run by the Canadian Internet Registration Authority, the `.ca` registry. Protected blocks known malware, phishing and botnet domains. Lookups are encrypted with DNS over TLS when the network allows it. The network's own DNS still answers its local names.

Some networks block outside DNS servers, such as hotel Wi-Fi with a sign-in page, or some workplaces. `cannux-dns-watchdog.timer` checks every minute: when Shield can't be reached, it switches to the network's DNS, and when Shield is back, it switches back. While Shield is in use, it also keeps network links from acting as DNS *default routes*, so public names aren't sent to the network's DNS as well. With NetworkManager, a dispatcher script (`/usr/lib/NetworkManager/dispatcher.d/90-cannux-dns`) also runs the watchdog as soon as a connection comes up or changes, because NetworkManager makes each link it brings up a default route again ([decision 0006](https://github.com/cannux/cannux/blob/main/decisions/0006-dns-with-networkmanager.md)). The public resolvers compiled into systemd are never used (`FallbackDNS=` is empty). To see which is in use: `resolvectl query cannux.ca` shows whether the answer came from the Global servers (Shield) or a link.

To stop using Shield:

```sh
sudo systemctl disable --now cannux-dns-watchdog.timer
sudo touch /etc/NetworkManager/dispatcher.d/90-cannux-dns   # if NetworkManager is installed
printf '[Resolve]\nDNS=\nDomains=\n' | sudo tee /etc/systemd/resolved.conf.d/90-local.conf
sudo systemctl restart systemd-resolved
```

**Languages.** Canadian English and French (`en_CA.UTF-8`, `fr_CA.UTF-8`) are generated when the package is first installed, and English is the default until the installer lets people choose. Your own choices are kept: the package doesn't change them on upgrade. To switch to French: `sudo update-locale LANG=fr_CA.UTF-8`, then log in again.

**Automatic updates.** `unattended-upgrades` installs Debian's security updates and stable point releases every day, the same updates it installs on Debian. The computer is never restarted automatically. Cannux's settings are in `/etc/apt/apt.conf.d/52cannux-unattended-upgrades`. They name the Debian release (`trixie`) because Debian's own settings use the system's codename, which on Cannux matches no Debian archive.

> **For now, updates come directly from Debian and are not reviewed by Cannux.** This is temporary. Once Cannux runs its own package archive, updates will come from it, after Cannux's checks (signature, reproducible rebuild, public ledger, review of anything flagged), and these settings will name the Cannux archive instead. See [decision 0005](https://github.com/cannux/cannux/blob/main/decisions/0005-baseline-system-defaults.md#updates-before-and-after-the-cannux-archive).

To turn automatic updates off:

```sh
echo 'APT::Periodic::Unattended-Upgrade "0";' | sudo tee /etc/apt/apt.conf.d/99local
```

### Firewall

`cannux-firewall.service` blocks incoming connections that nothing on the computer asked for. Outgoing connections and their replies are allowed, and so are ping and the messages networks need to work. The rules are in their own nftables table (`inet cannux`), loaded from `/usr/lib/cannux/firewall.nft`, so rules added by other software stay in place.

To allow a service, add a rule in `/etc/cannux/firewall.d/`. There are examples for SSH and for virtual machines or containers on this computer:

```sh
sudo cp /usr/share/doc/cannux-settings/examples/ssh.nft /etc/cannux/firewall.d/
sudo systemctl reload cannux-firewall
sudo nft list table inet cannux    # show the rules in use
```

Starting another firewall (`nftables.service` with your own `/etc/nftables.conf`, `firewalld` or `ufw`) stops Cannux's firewall, so only one decides. To turn it off without another one: `sudo systemctl disable --now cannux-firewall`.

### Kernel hardening

`/usr/lib/sysctl.d/60-cannux-hardening.conf` adds kernel settings that Debian doesn't have, recommended by the Kernel Self-Protection Project and chosen because they don't get in the way of ordinary use ([decision 0007](https://github.com/cannux/cannux/blob/main/decisions/0007-kernel-hardening.md)):

| Setting | What it does |
|---|---|
| `kernel.kptr_restrict = 1` | Hides kernel memory addresses from programs. Administrators still see them through `sudo`. |
| `kernel.yama.ptrace_scope = 1` | A program can only inspect or control its own child processes. Debuggers still work on programs they start; attaching to a running program needs `sudo`. |
| `net.core.bpf_jit_harden = 2` | Hardens the kernel's BPF compiler against JIT spraying. |
| `dev.tty.ldisc_autoload = 0` | Rarely used terminal drivers are no longer loaded on request. |
| `fs.protected_fifos = 2` | Programs can't be tricked into writing to a pipe another user created in a shared folder such as `/tmp`. |
| `net.ipv4.conf.*.accept_redirects`, `secure_redirects`, `send_redirects`, `net.ipv6.conf.*.accept_redirects` `= 0` | Ignores ICMP redirects, which let another machine on the network change your routes, and never sends them. |

To change one, put it in a file in `/etc/sysctl.d/` such as `99-local.conf`, then run `sudo sysctl --system`. For example, to attach a debugger to running programs without `sudo`:

```
echo 'kernel.yama.ptrace_scope = 0' | sudo tee /etc/sysctl.d/99-local.conf
sudo sysctl --system
```

To turn all of them off, create an empty `/etc/sysctl.d/60-cannux-hardening.conf` and restart.

### AppArmor

`cannux-minimal` depends on `apparmor`, so every Cannux system loads AppArmor's profiles at start-up and confines the programs they cover to what each profile allows. Debian turns AppArmor on in its kernel, but without the `apparmor` package nothing is loaded, which is how the first Cannux images were. Other packages add their own profiles as they're installed. AppArmor deliberately doesn't start in live sessions, whose overlay file system its path-based rules don't match reliably; installed systems load it at every start. `sudo aa-status` lists what is loaded and in which mode ([decision 0007](https://github.com/cannux/cannux/blob/main/decisions/0007-kernel-hardening.md)).

### GNOME defaults

`cannux-desktop` sets GNOME's defaults in `/usr/share/glib-2.0/schemas/90_cannux.gschema.override`: a taskbar at the bottom (the Dash to Panel extension) with Firefox, Files, Terminal and Settings pinned; desktop icons (Desktop Icons NG); tray icons for background apps (AppIndicator); minimize and maximize buttons on windows; the battery percentage; and Cannux's wallpaper. A system-wide dconf default (`/etc/dconf/db/local.d/50-cannux`, with the `/etc/dconf/profile/user` profile that enables it) keeps Dash to Panel from announcing an update at every new session; after changing that folder, run `sudo dconf update`. They're defaults, not locks: each person can change them in Settings or in the Extensions app. To change them for everyone, put a later-sorting file such as `99_local.gschema.override` in the same folder, then run `sudo glib-compile-schemas /usr/share/glib-2.0/schemas`.

Settings → Appearance offers GNOME's wallpapers and Cannux's. Debian's wallpaper themes (from `desktop-base`, whose theme system Cannux's wallpaper uses) stay installed but are set aside with `dpkg-divert`, in `/usr/share/cannux/hidden/gnome-background-properties/`; `dpkg-divert --list cannux-desktop` lists them. Removing `cannux-desktop` puts them back.

### Browser privacy defaults

`cannux-desktop` sets defaults for both browsers with their enterprise policies (decision 0010):

- **Firefox ESR** (`/usr/lib/firefox-esr/distribution/policies.json`): telemetry and studies off; Qwant as the search engine and the home page; no sponsored tiles, stories or suggestions, and no extension or feature recommendations; Debian's "Debian packages" search engine removed; and encrypted DNS (DNS over HTTPS) always to CIRA Canadian Shield, the same service as the system's DNS, falling back to the system's DNS if Shield can't be reached. Everything but telemetry and studies can be changed in Firefox's settings. To set your own policies instead, put a `policies.json` in `/etc/firefox/policies/`: Firefox then uses that file and ignores Cannux's.
- **Chromium**: usage statistics and Google's spelling, error-page and URL-collection services are off (`/etc/chromium/policies/managed/cannux.json`, locked). Qwant as the search engine, home page and new tab page are only recommended (`/etc/chromium/policies/recommended/cannux.json`), so each person can change them in Chromium's settings. Chromium's first-start preferences (`/etc/chromium/master_preferences`) also say Qwant: Debian's, which set debian.org as the home page and would win over the recommended policy, are set aside as `master_preferences.debian`.

Both keep Safe Browsing, the warnings about phishing and malware sites, which downloads its lists from Google. If you set your own DNS servers for the system (see above), Firefox still uses Shield until you change it in Settings, Privacy & Security, DNS over HTTPS.

### Wi-Fi sign-in pages

`cannux-desktop` installs Debian's connectivity check (`network-manager-config-connectivity-debian`). Every few minutes, and after each connection, NetworkManager fetches `http://network-test.debian.org/nm`. If the network intercepts it, as hotel and airport Wi-Fi do until you sign in, GNOME opens the sign-in page by itself. Debian's server sees your IP address each time (decision 0010); Cannux plans to run its own. To turn the check off, create `/etc/NetworkManager/conf.d/20-connectivity-debian.conf` containing `[connectivity]` and `enabled=false` on separate lines, then run `sudo systemctl reload NetworkManager`.

### fastfetch

If `fastfetch` is installed, it shows the red Cannux maple leaf (from `cannux-artwork`) beside the system information, with its labels in red. The settings are in `/etc/xdg/fastfetch/config.jsonc`; your own `~/.config/fastfetch/config.jsonc` replaces them. For narrow terminals there is a smaller leaf: `fastfetch --logo /usr/share/cannux/ascii/small-logo.txt`.

## Building

```sh
sudo apt install debhelper
dpkg-buildpackage -us -uc -b
```

The **Build package** workflow builds both packages on every push and keeps them as an artifact. `cannux-live` builds them from a pinned commit for the test images.

## Contributing

Contributions are welcome. Please read the [contributing guide](https://github.com/cannux/.github/blob/main/CONTRIBUTING.md) and the [security policy](https://github.com/cannux/.github/blob/main/SECURITY.md) and follow the [code of conduct](https://github.com/cannux/.github/blob/main/CODE_OF_CONDUCT.md). All commits must be signed.

## Licence

[GNU General Public License v3.0](LICENCE)

---

<details>
<summary><strong>Français</strong></summary>

<br>

**cannux-defaults** : Métapaquet qui définit le bureau, les applications, les paramètres régionaux et les réglages par défaut de Cannux.

> **État : en cours.** `cannux-settings` (heure et DNS canadiens; langues, mises à jour automatiques et pare-feu à partir de la 0.2.0; durcissement du noyau à partir de la 0.5.0) `cannux-minimal` et, à partir de la 0.7.0, `cannux-desktop` et `cannux-firmware` sont dans les images de test de Cannux. L'environnement de bureau suivra la décision 0002.

#### Description

Un métapaquet qui installe ce qu'une installation par défaut de Cannux comprend : l'environnement de bureau, les applications de base, les paramètres régionaux anglais et français, et les réglages par défaut de Cannux. Chaque paquet dont il dépend est énuméré ici, pour que le contenu d'une installation de Cannux soit facile à consulter et à examiner.

#### Paquets et réglages

Chaque édition de Cannux est un métapaquet ([décision 0008](https://github.com/cannux/cannux/blob/main/decisions/0008-cannux-editions.md#0008-les-éditions-de-cannux)) :

- `cannux-minimal` : métapaquet de ce que tout système Cannux comprend : le `base-files` de Cannux, `cannux-settings` et AppArmor.
- `cannux-desktop` : métapaquet de l'édition de bureau, pour les ordinateurs de bureau et les portables : `cannux-minimal`, plus le bureau GNOME ([décision 0002](https://github.com/cannux/cannux/blob/main/decisions/0002-default-desktop.md#0002-le-bureau-par-défaut)), NetworkManager, le son avec PipeWire (et l'audio Bluetooth), les profils d'énergie, le Bluetooth, l'impression avec CUPS (sans pilote, en réseau et par USB), Firefox ESR et Chromium (en français, avec les dictionnaires anglais et français et des réglages de confidentialité) et l'écran de démarrage de Tuque.
- `cannux-firmware` : métapaquet des micrologiciels pour le Wi-Fi, le Bluetooth, les cartes graphiques et le son courants, et du microcode des processeurs AMD et Intel ([décision 0009](https://github.com/cannux/cannux/blob/main/decisions/0009-firmware-and-microcode.md#0009-micrologiciels-et-microcode-des-processeurs)). La plupart ne sont pas des logiciels libres; ils proviennent de la section `non-free-firmware` de Debian. `cannux-desktop` le recommande. Pour un bureau sans micrologiciels non libres : `sudo apt purge cannux-firmware`, puis `sudo apt autoremove --purge`.
- `cannux-settings` : réglages par défaut, modifiables ou désactivables dans `/etc`.

**Heure :** `systemd-timesyncd` utilise l'heure officielle du Canada, tenue par le Conseil national de recherches (`time.nrc.ca`, `time.chu.nrc.ca`), avec le réseau de serveurs de Debian en secours.

**DNS :** `systemd-resolved` envoie les noms publics au [Bouclier canadien de l'ACEI](https://www.cira.ca/en/canadian-shield/configure/) (niveau Protégé), chiffrés avec DNS sur TLS lorsque le réseau le permet. Le DNS du réseau répond toujours à ses noms locaux. Si le Bouclier est injoignable, `cannux-dns-watchdog.timer` passe au DNS du réseau, puis revient au Bouclier dès qu'il est de nouveau joignable. Avec NetworkManager, un script de répartition (`/usr/lib/NetworkManager/dispatcher.d/90-cannux-dns`) lance aussi ce service dès qu'une connexion s'active ou change ([décision 0006](https://github.com/cannux/cannux/blob/main/decisions/0006-dns-with-networkmanager.md#0006-garder-les-réglages-dns-de-cannux-avec-networkmanager)). Pour voir lequel est utilisé : `resolvectl status`.

**Langues :** l'anglais et le français canadiens (`en_CA.UTF-8`, `fr_CA.UTF-8`) sont générés à la première installation du paquet, et l'anglais reste la langue par défaut jusqu'à ce que l'installateur permette de choisir. Vos choix sont conservés lors des mises à jour. Pour passer au français : `sudo update-locale LANG=fr_CA.UTF-8`, puis reconnectez-vous.

**Mises à jour automatiques :** `unattended-upgrades` installe chaque jour les mises à jour de sécurité de Debian et ses versions intermédiaires stables, comme sur Debian. L'ordinateur n'est jamais redémarré automatiquement. Pour l'instant, ces mises à jour viennent directement de Debian, sans examen par Cannux; c'est temporaire. Lorsque Cannux exploitera sa propre archive de paquets, elles en viendront, après les vérifications de Cannux (voir la [décision 0005](https://github.com/cannux/cannux/blob/main/decisions/0005-baseline-system-defaults.md#les-mises-à-jour-avant-et-après-larchive-de-cannux)). Pour les désactiver : `echo 'APT::Periodic::Unattended-Upgrade "0";' | sudo tee /etc/apt/apt.conf.d/99local`.

**Pare-feu :** `cannux-firewall.service` bloque les connexions entrantes que rien sur l'ordinateur n'a demandées. Les connexions sortantes et leurs réponses sont permises. Pour autoriser un service, ajoutez une règle dans `/etc/cannux/firewall.d/` (exemples pour SSH et les machines virtuelles dans `/usr/share/doc/cannux-settings/examples/`), puis `sudo systemctl reload cannux-firewall`. Démarrer un autre pare-feu (`nftables`, `firewalld` ou `ufw`) arrête celui de Cannux. Pour le désactiver : `sudo systemctl disable --now cannux-firewall`.

**Durcissement du noyau :** `/usr/lib/sysctl.d/60-cannux-hardening.conf` ajoute des réglages du noyau que Debian n'a pas : les adresses mémoire du noyau sont cachées aux programmes, un programme ne peut inspecter que ses propres processus enfants (`kernel.yama.ptrace_scope = 1`; un débogueur fonctionne toujours sur les programmes qu'il lance), les redirections ICMP sont ignorées, et d'autres ([décision 0007](https://github.com/cannux/cannux/blob/main/decisions/0007-kernel-hardening.md#0007-durcissement-du-noyau-par-défaut)). Pour en changer un, mettez-le dans un fichier de `/etc/sysctl.d/`, comme `99-local.conf`, puis `sudo sysctl --system`. Pour tous les désactiver, créez un fichier `/etc/sysctl.d/60-cannux-hardening.conf` vide et redémarrez.

**AppArmor :** `cannux-minimal` dépend d'`apparmor`, si bien que chaque système Cannux charge les profils d'AppArmor au démarrage et confine les programmes qu'ils couvrent à ce que chaque profil permet. Debian active AppArmor dans son noyau, mais sans le paquet `apparmor`, rien n'est chargé, comme c'était le cas dans les premières images de Cannux. AppArmor ne démarre délibérément pas dans les sessions live; les systèmes installés le chargent à chaque démarrage. `sudo aa-status` liste ce qui est chargé et dans quel mode ([décision 0007](https://github.com/cannux/cannux/blob/main/decisions/0007-kernel-hardening.md#0007-durcissement-du-noyau-par-défaut)).

**Réglages par défaut de GNOME :** `cannux-desktop` règle les valeurs par défaut de GNOME dans `/usr/share/glib-2.0/schemas/90_cannux.gschema.override` : une barre des tâches en bas (l'extension Dash to Panel) avec Firefox, Fichiers, Terminal et Paramètres épinglés, les icônes du bureau, les icônes de la zone de notification, les boutons Réduire et Agrandir, le pourcentage de la batterie et le fond d'écran de Cannux, sans l'annonce de mise à jour de Dash to Panel à chaque nouvelle session (une valeur par défaut dconf pour tout le système, dans `/etc/dconf/db/local.d/50-cannux`; après une modification, lancez `sudo dconf update`). Ce sont des valeurs par défaut, pas des verrous : chacun peut les changer dans Paramètres ou dans l'application Extensions. Apparence, dans Paramètres, propose les fonds d'écran de GNOME et celui de Cannux; les thèmes de fonds d'écran de Debian (de `desktop-base`) restent installés, mais sont mis de côté avec `dpkg-divert` (`dpkg-divert --list cannux-desktop`).

**Confidentialité des navigateurs :** `cannux-desktop` règle les deux navigateurs avec leurs politiques d'entreprise (décision 0010). Firefox ESR (`/usr/lib/firefox-esr/distribution/policies.json`) : télémétrie et études désactivées; Qwant comme moteur de recherche et page d'accueil; pas de tuiles, d'articles ni de suggestions commandités, ni de recommandations d'extensions ou de fonctions; et le DNS chiffré (DNS par HTTPS) toujours vers Bouclier canadien de l'ACEI, le même service que le DNS du système, avec repli sur le DNS du système si le Bouclier est injoignable. Tout sauf la télémétrie et les études peut être changé dans les paramètres de Firefox; pour imposer vos propres politiques, placez un `policies.json` dans `/etc/firefox/policies/`, que Firefox utilise alors à la place de celui de Cannux. Chromium : les statistiques d'utilisation et les services de Google pour l'orthographe, les pages d'erreur et la collecte d'adresses sont désactivés (`/etc/chromium/policies/managed/cannux.json`, verrouillé); Qwant comme moteur de recherche, page d'accueil et nouvel onglet n'est que recommandé (`/etc/chromium/policies/recommended/cannux.json`), donc modifiable. Les préférences de premier démarrage de Chromium (`/etc/chromium/master_preferences`) indiquent aussi Qwant : celles de Debian, qui mettaient debian.org comme page d'accueil, sont mises de côté (`master_preferences.debian`). Le moteur de recherche « Debian packages » que Debian ajoute à Firefox est retiré. Les deux gardent la Navigation sécurisée, les avertissements sur les sites d'hameçonnage et malveillants, qui télécharge ses listes chez Google.

**Pages de connexion Wi-Fi :** `cannux-desktop` installe la vérification de connectivité de Debian (`network-manager-config-connectivity-debian`). Toutes les quelques minutes et après chaque connexion, NetworkManager consulte `http://network-test.debian.org/nm`; si le réseau intercepte la requête, comme le Wi-Fi des hôtels et des aéroports avant la connexion, GNOME ouvre la page de connexion tout seul. Le serveur de Debian voit votre adresse IP à chaque fois (décision 0010); Cannux prévoit d'avoir le sien. Pour désactiver la vérification, créez `/etc/NetworkManager/conf.d/20-connectivity-debian.conf` contenant `[connectivity]` et `enabled=false` sur deux lignes, puis lancez `sudo systemctl reload NetworkManager`.

**fastfetch :** s'il est installé, `fastfetch` affiche la feuille d'érable rouge de Cannux (de `cannux-artwork`) à côté des informations du système. Les réglages sont dans `/etc/xdg/fastfetch/config.jsonc`; votre propre `~/.config/fastfetch/config.jsonc` les remplace. Pour les terminaux étroits, une feuille plus petite : `fastfetch --logo /usr/share/cannux/ascii/small-logo.txt`.

#### Contribuer

Les contributions sont les bienvenues. Veuillez lire le [guide de contribution](https://github.com/cannux/.github/blob/main/CONTRIBUTING.md) et la [politique de sécurité](https://github.com/cannux/.github/blob/main/SECURITY.md) et respecter le [code de conduite](https://github.com/cannux/.github/blob/main/CODE_OF_CONDUCT.md). Toutes les validations (commits) doivent être signées.

#### Licence

[Licence publique générale GNU v3.0](LICENCE)

</details>

<p align="center"><sub>Part of <a href="https://cannux.ca/">Cannux</a>, a community-run sovereign Canadian Linux distribution · Not affiliated with the Government of Canada</sub></p>
