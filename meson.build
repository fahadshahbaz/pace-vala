project('pace', ['c', 'vala'],
  version: '0.1.0',
  meson_version: '>= 0.59.0',
  default_options: [
    'warning_level=2',
    'werror=false',
  ],
)

gnome = import('gnome')

cc = meson.get_compiler('c')
m_dep = cc.find_library('m', required: false)

add_project_arguments(
  cc.get_supported_arguments([
    '-Wno-unused-parameter',
    '-Wno-unused-variable',
    '-Wno-unused-but-set-variable',
    '-Wno-discarded-qualifiers',
    '-Wno-cast-function-type',
  ]),
  language: 'c',
)

dependencies = [
  dependency('glib-2.0', version: '>= 2.70'),
  dependency('gobject-2.0'),
  dependency('gio-2.0'),
  dependency('gtk4', version: '>= 4.10'),
  dependency('libadwaita-1', version: '>= 1.4'),
  dependency('pango'),
  dependency('sqlite3'),
  m_dep,
]

pulse_dep = dependency('libpulse', required: false)
pulse_glib_dep = dependency('libpulse-mainloop-glib', required: false)

if pulse_dep.found() and pulse_glib_dep.found()
  add_project_arguments('-DHAVE_PULSEAUDIO=1', language: 'c')
  dependencies += [pulse_dep, pulse_glib_dep]
endif

resources = gnome.compile_resources(
  'pace-resources',
  'data/pace.gresource.xml',
  source_dir: 'data',
  c_name: 'pace',
)

inc = include_directories('src')

sources = files(
  'src/main.vala',
  'src/window.vala',
  'src/mode_bar.vala',
  'src/results_view.vala',
  'src/result_chart.vala',
  'src/stats_store.vala',
  'src/stats_view.vala',
  'src/heatmap_widget.vala',
  'src/momentum_trend_chart.vala',
  'src/engine.vala',
  'src/canvas.vala',
  'src/theme.vala',
  'src/command_palette.vala',
  'src/config_store.vala',
  'src/sound_backend.c',
  'src/sound_manager.vala',
)

executable('pace',
  sources,
  resources,
  include_directories: inc,
  dependencies: dependencies,
  install: true,
)

install_data(
  'data/dev.fahadshahbaz.pace.desktop',
  install_dir: get_option('datadir') / 'applications',
)

install_data(
  'data/dev.fahadshahbaz.pace.svg',
  install_dir: get_option('datadir') / 'icons/hicolor/scalable/apps',
)

foreach s : ['16x16', '22x22', '24x24', '32x32', '48x48', '64x64', '128x128', '256x256', '512x512']
  install_data(
    'data/icons/hicolor' / s / 'apps/dev.fahadshahbaz.pace.png',
    install_dir: get_option('datadir') / 'icons/hicolor' / s / 'apps',
  )
endforeach

test_sources = files(
  'tests/test_engine.vala',
  'src/engine.vala',
)

test_exe = executable('test-engine',
  test_sources,
  resources,
  dependencies: [
    dependency('glib-2.0', version: '>= 2.70'),
    dependency('gobject-2.0'),
    dependency('gio-2.0'),
    m_dep,
  ],
  install: false,
)

test('engine-tests', test_exe, args: ['--tap'], protocol: 'tap')

canvas_test_sources = files(
  'tests/test_canvas.vala',
  'src/canvas.vala',
  'src/engine.vala',
  'src/theme.vala',
  'src/config_store.vala',
)

canvas_test_exe = executable('test-canvas',
  canvas_test_sources,
  resources,
  dependencies: dependencies,
  install: false,
)

test('canvas-tests', canvas_test_exe, args: ['--tap'], protocol: 'tap', is_parallel: false)

window_test_sources = files(
  'tests/test_window.vala',
  'src/window.vala',
  'src/mode_bar.vala',
  'src/results_view.vala',
  'src/result_chart.vala',
  'src/stats_store.vala',
  'src/stats_view.vala',
  'src/heatmap_widget.vala',
  'src/momentum_trend_chart.vala',
  'src/canvas.vala',
  'src/engine.vala',
  'src/theme.vala',
  'src/command_palette.vala',
  'src/config_store.vala',
  'src/sound_backend.c',
  'src/sound_manager.vala',
)

window_test_exe = executable('test-window',
  window_test_sources,
  resources,
  include_directories: inc,
  dependencies: dependencies,
  install: false,
)

test('window-tests', window_test_exe, args: ['--tap'], protocol: 'tap', is_parallel: false)

