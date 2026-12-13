# SPDX-FileCopyrightText: 2026 Ingo Ruhnke <grumbel@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later

# Cross-build only the codecs used by Milestone 1.
set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
set(SDLIMAGE_BACKEND_STB ON CACHE BOOL "")
foreach(codec AVIF TIF WEBP PNG_LIBPNG PNG_SAVE JPG_SAVE)
  set(SDLIMAGE_${codec} OFF CACHE BOOL "")
endforeach()
add_subdirectory(image EXCLUDE_FROM_ALL)
if(ENABLE_SOUND)
  set(SDLMIXER_VENDORED ON CACHE BOOL "")
  set(SDLMIXER_DEPS_SHARED OFF CACHE BOOL "")
  foreach(codec FLAC GME MP3 MIDI OPUS VORBIS_VORBISFILE WAVPACK)
    set(SDLMIXER_${codec} OFF CACHE BOOL "")
  endforeach()
  # libxmp 4.6 declares a pre-3.5 policy baseline.
  set(CMAKE_POLICY_VERSION_MINIMUM 3.5)
  add_subdirectory(mixer EXCLUDE_FROM_ALL)
endif()
