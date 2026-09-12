project('pace', ['c', 'vala'],
  version: '0.1.0',
  meson_version: '>= 0.59.0',
  default_options: [
    'warning_level=2',
    'werror=false',
  ],
)

gnome = import('gnome')

dependencies = [
  dependency('glib-2.0', version: '>= 2.70'),
  dependency('gobject-2.0'),
  dependency('gio-2.0'),
  dependency('gtk4', version: '>= 4.10'),
  dependency('libadwaita-1', version: '>= 1.4'),
  dependency('pango'),
]

resources = gnome.compile_resources(
  'pace-resources',
  'data/pace.gresource.xml',
  source_dir: 'data',
  c_name: 'pace',
)

sources = files(
  'src/main.vala',
  'src/window.vala',
)

executable('pace',
  sources,
  resources,
  dependencies: dependencies,
  install: false,
)
