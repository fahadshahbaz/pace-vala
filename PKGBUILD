# Maintainer: Fahad Shahbaz
pkgname=pace-bin
_pkgname=pace
pkgver=0.1.0
pkgrel=1
pkgdesc="A minimalistic, keyboard-centric typing experience (prebuilt binary)"
arch=('x86_64')
url="https://github.com/fahadshahbaz/pace"
license=('GPL-3.0-or-later')
depends=('gtk4' 'libadwaita' 'sqlite')
provides=('pace')
conflicts=('pace' 'pace-git')
source_x86_64=("https://github.com/fahadshahbaz/pace/releases/download/v${pkgver}/pace-v${pkgver}-linux-x86_64.tar.gz")
sha256sums_x86_64=('SKIP')

package() {
  install -Dm755 "$srcdir/pace" "$pkgdir/usr/bin/pace"
  install -Dm644 "$srcdir/dev.fahadshahbaz.pace.desktop" "$pkgdir/usr/share/applications/dev.fahadshahbaz.pace.desktop"
  install -Dm644 "$srcdir/dev.fahadshahbaz.pace.svg" "$pkgdir/usr/share/icons/hicolor/scalable/apps/dev.fahadshahbaz.pace.svg"
}
