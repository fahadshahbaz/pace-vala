# Maintainer: Fahad Shahbaz <fahad@example.com>
pkgname=pace-git
_pkgname=pace
pkgver=0.1.0
pkgrel=1
pkgdesc="A minimalistic, keyboard-centric typing experience"
arch=('x86_64' 'aarch64')
url="https://github.com/fahadshahbaz/pace"
license=('GPL-3.0-or-later')
depends=('gtk4' 'libadwaita' 'sqlite')
makedepends=('git' 'meson' 'ninja' 'vala')
provides=('pace')
conflicts=('pace')
source=("git+https://github.com/fahadshahbaz/pace.git")
sha256sums=('SKIP')

pkgver() {
  cd "$srcdir/pace"
  printf "r%s.%s" "$(git rev-list --count HEAD)" "$(git rev-parse --short HEAD)"
}

build() {
  arch-meson "$srcdir/pace" build
  meson compile -C build
}

package() {
  meson install -C build --destdir "$pkgdir"
}
