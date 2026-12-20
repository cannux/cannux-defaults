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

> **Status: in progress.** `cannux-settings` (Canadian time and DNS) and the first version of `cannux-minimal` are in the Cannux test images. The desktop and applications come after decision 0002.

## What it is

A metapackage that pulls in what a default Cannux install includes: the desktop environment, core applications, English and French locales, and Cannux's default settings. Every package it depends on is listed here, so the contents of a Cannux install are easy to see and review.

## Packages

| Package | What it does |
| --- | --- |
| `cannux-minimal` | Metapackage: what every Cannux system includes. For now, Cannux's `base-files` and `cannux-settings`. |
| `cannux-settings` | Cannux's default settings, as drop-in files in `/usr/lib` (see below). |

A desktop metapackage will follow once the default desktop is chosen (decision 0002).

## Default settings

Every setting is a drop-in file in `/usr/lib`, so no file owned by another package is changed, and each one can be overridden with a file in `/etc`.

**Time.** `systemd-timesyncd` sets the clock from Canada's official time, kept by the National Research Council: `time.nrc.ca` and `time.chu.nrc.ca`. Debian's pool remains the fallback. To use other servers, put your own `NTP=` line in `/etc/systemd/timesyncd.conf.d/`.

**DNS.** `systemd-resolved` sends public names to [CIRA Canadian Shield](https://www.cira.ca/en/canadian-shield/configure/) (Protected), run by the Canadian Internet Registration Authority, the `.ca` registry. Protected blocks known malware, phishing and botnet domains. Lookups are encrypted with DNS over TLS when the network allows it. The network's own DNS still answers its local names.

Some networks block outside DNS servers, such as hotel Wi-Fi with a sign-in page, or some workplaces. `cannux-dns-watchdog.timer` checks every minute: when Shield can't be reached, it switches to the network's DNS, and when Shield is back, it switches back. While Shield is in use, it also keeps network links from acting as DNS *default routes*, so public names aren't sent to the network's DNS as well. The public resolvers compiled into systemd are never used (`FallbackDNS=` is empty). To see which is in use: `resolvectl query cannux.ca` shows whether the answer came from the Global servers (Shield) or a link.

To stop using Shield:

```sh
sudo systemctl disable --now cannux-dns-watchdog.timer
printf '[Resolve]\nDNS=\nDomains=\n' | sudo tee /etc/systemd/resolved.conf.d/90-local.conf
sudo systemctl restart systemd-resolved
```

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

> **État : en cours.** `cannux-settings` (heure et DNS canadiens) et la première version de `cannux-minimal` sont dans les images de test de Cannux. Le bureau et les applications suivront la décision 0002.

#### Description

Un métapaquet qui installe ce qu'une installation par défaut de Cannux comprend : l'environnement de bureau, les applications de base, les paramètres régionaux anglais et français, et les réglages par défaut de Cannux. Chaque paquet dont il dépend est énuméré ici, pour que le contenu d'une installation de Cannux soit facile à consulter et à examiner.

#### Paquets et réglages

- `cannux-minimal` : métapaquet de ce que tout système Cannux comprend; pour l'instant, le `base-files` de Cannux et `cannux-settings`.
- `cannux-settings` : réglages par défaut, sous forme de fichiers complémentaires dans `/usr/lib`, modifiables dans `/etc`.

**Heure :** `systemd-timesyncd` utilise l'heure officielle du Canada, tenue par le Conseil national de recherches (`time.nrc.ca`, `time.chu.nrc.ca`), avec le réseau de serveurs de Debian en secours.

**DNS :** `systemd-resolved` envoie les noms publics au [Bouclier canadien de l'ACEI](https://www.cira.ca/en/canadian-shield/configure/) (niveau Protégé), chiffrés avec DNS sur TLS lorsque le réseau le permet. Le DNS du réseau répond toujours à ses noms locaux. Si le Bouclier est injoignable, `cannux-dns-watchdog.timer` passe au DNS du réseau, puis revient au Bouclier dès qu'il est de nouveau joignable. Pour voir lequel est utilisé : `resolvectl status`.

#### Contribuer

Les contributions sont les bienvenues. Veuillez lire le [guide de contribution](https://github.com/cannux/.github/blob/main/CONTRIBUTING.md) et la [politique de sécurité](https://github.com/cannux/.github/blob/main/SECURITY.md) et respecter le [code de conduite](https://github.com/cannux/.github/blob/main/CODE_OF_CONDUCT.md). Toutes les validations (commits) doivent être signées.

#### Licence

[Licence publique générale GNU v3.0](LICENCE)

</details>

<p align="center"><sub>Part of <a href="https://cannux.ca/">Cannux</a>, a community-run sovereign Canadian Linux distribution · Not affiliated with the Government of Canada</sub></p>
