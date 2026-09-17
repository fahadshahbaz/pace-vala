# Maintainer: Fahad Shahbaz <fahad@example.com>
pkgname=pace-git
pkgver=0.1.0
pkgrel=1
pkgdesc="A minimalistic, keyboard-centric typing experience"
arch=('x86_64')
url="https://github.com/fahadshahbaz/pace"
license=('GPL3')
depends=('gtk4' 'libadwaita' 'sqlite3')
makedepends=('git' 'meson' 'ninja' 'vala')
provides=('pace')
conflicts=('pace')
source=("git+https://github.com/fahadshahbaz/pace.git")
sha256sums=('SKIP')

pkgver() {
  cd "\$srcdir/pace"
  printf "r%s.%s" "\$(git rev-list --count HEAD)" "\$(git rev-parse --short HEAD)"
}

build() {
  cd "\$srcdir/pace"
  arch-meson build
  meson compile -C build
}

package() {
  cd "\$srcdir/pace"
  meson install -C build --destdir "\$pkgdir"
}
