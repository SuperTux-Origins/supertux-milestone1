// SPDX-FileCopyrightText: 2003-2006 SuperTux Development Team
// SPDX-FileCopyrightText: 2024-2026 SuperTux Milestone 1 port contributors
// SPDX-License-Identifier: GPL-3.0-or-later

// SDL version selection and compatibility helpers.
// Under USE_SDL3, SDL 1.2-shaped APIs used by this codebase are shimmed here
// so gameplay files stay free of scattered version ifdefs.

#ifndef SUPERTUX_PLATFORM_CONFIG_H
#define SUPERTUX_PLATFORM_CONFIG_H

#ifdef USE_SDL3

// Shared SDL 1.2 event and key names still used by gameplay.
#define SDL_ENABLE_OLD_NAMES
#include <SDL3/SDL.h>
#include <SDL3_image/SDL_image.h>
#ifndef NOSOUND
#include <SDL3_mixer/SDL_mixer.h>
typedef MIX_Audio Mix_Chunk;
typedef MIX_Audio Mix_Music;
#define Mix_GetError SDL_GetError
extern MIX_Mixer* st_mixer;
void st_play_music(MIX_Audio*, int);
void st_halt_music();
#endif
#ifndef NOOPENGL
#include "gl_compat.h"
#endif

#define IMG_Load_RW IMG_Load_IO
#define IMG_GetError SDL_GetError
#define SDL_FillRect SDL_FillSurfaceRect
typedef bool ST_KeyState;
inline SDL_Keycode st_key(const SDL_Event& e) { return e.key.key; }
inline void st_set_key(SDL_Event& e, SDL_Keycode key) { e.key.key = key; }
inline size_t st_read(SDL_IOStream* f, void* p, size_t n) { return SDL_ReadIO(f, p, n); }
inline void st_show_cursor(bool show) { if (show) SDL_ShowCursor(); else SDL_HideCursor(); }
inline bool st_lock(SDL_Surface* s) { return SDL_LockSurface(s); }
inline const SDL_PixelFormatDetails* st_format(SDL_Surface* s)
{ return SDL_GetPixelFormatDetails(s->format); }
inline int st_bits(SDL_Surface* s) { return SDL_BITSPERPIXEL(s->format); }
inline int st_bytes(SDL_Surface* s) { return SDL_BYTESPERPIXEL(s->format); }
inline int st_blit(SDL_Surface* s, const SDL_Rect* r, SDL_Surface* d, SDL_Rect* t)
{ return SDL_BlitSurface(s, r, d, t) ? 0 : -1; }
#define st_map_RGB SDL_MapSurfaceRGB
#define st_map_RGBA SDL_MapSurfaceRGBA
inline SDL_Surface* SDL_CreateRGBSurface(Uint32, int w, int h, int depth,
                                         Uint32 r, Uint32 g, Uint32 b, Uint32 a)
{ return SDL_CreateSurface(w, h, SDL_GetPixelFormatForMasks(depth, r, g, b, a)); }
inline int st_touch_count()
{
  int count = 0;
  SDL_free(SDL_GetTouchDevices(&count));
  return count;
}
void platform_text_input(bool enabled);

/* --- Types renamed in SDL3 --- */
typedef SDL_Keycode SDLKey;
typedef SDL_Keymod  SDLMod;

/* --- Surface flags removed or unused in SDL3 --- */
#ifndef SDL_HWSURFACE
#define SDL_HWSURFACE   0
#endif
#ifndef SDL_SWSURFACE
#define SDL_SWSURFACE   0
#endif
#ifndef SDL_ANYFORMAT
#define SDL_ANYFORMAT   0
#endif
#ifndef SDL_HWPALETTE
#define SDL_HWPALETTE   0
#endif
#ifndef SDL_DOUBLEBUF
#define SDL_DOUBLEBUF   0
#endif

/* Alpha / colour-key flag bits (SDL1 values still tested by this tree). */
#ifndef SDL_SRCALPHA
#define SDL_SRCALPHA    0x00010000
#endif
#ifndef SDL_SRCCOLORKEY
#define SDL_SRCCOLORKEY 0x00002000
#endif
#ifndef SDL_RLEACCELOK
#define SDL_RLEACCELOK  0
#endif
#ifndef SDL_RLEACCEL
#define SDL_RLEACCEL    0
#endif

/* Keyboard state */
inline const bool* SDL_GetKeyState(int* count) { return SDL_GetKeyboardState(count); }

/* SDL3 keyboard state is indexed by scancode, not keycode. */
inline bool st_key_held(const bool* keystate, SDL_Keycode key)
{
  if (!keystate)
    return false;
  return keystate[SDL_GetScancodeFromKey(key, NULL)] != 0;
}

/**
 * Escape / menu keys. Esc and Android Back are always active.
 * Optional Menu binding is PlayerKeymap::menu (default Tab); implemented
 * in player.cpp so it can read the live keymap.
 */
bool st_is_escape_key(SDL_Keycode key);
bool st_is_escape_event(const SDL_Event& event);

/* Key-repeat / UNICODE: approximate no-ops under SDL3. */
#ifndef SDL_DEFAULT_REPEAT_DELAY
#define SDL_DEFAULT_REPEAT_DELAY 500
#endif
#ifndef SDL_DEFAULT_REPEAT_INTERVAL
#define SDL_DEFAULT_REPEAT_INTERVAL 30
#endif
inline void SDL_EnableKeyRepeat(int, int) {}
inline int  SDL_EnableUNICODE(int) { return 1; }

/* DisplayFormat* removed in SDL3 — convert to a convenient 32-bit format. */
inline SDL_Surface* SDL_DisplayFormat(SDL_Surface* src)
{
  if (!src)
    return 0;
  SDL_Surface* conv = SDL_ConvertSurface(src, SDL_PIXELFORMAT_XRGB8888);
  if (!conv)
    conv = SDL_ConvertSurface(src, SDL_PIXELFORMAT_RGBA8888);
  return conv;
}

inline SDL_Surface* SDL_DisplayFormatAlpha(SDL_Surface* src)
{
  if (!src)
    return 0;
  return SDL_ConvertSurface(src, SDL_PIXELFORMAT_RGBA8888);
}

/*
 * Stretch blit for software path.
 *
 * SDL_SoftStretch requires identical pixel formats. Our SDL3 DisplayFormat
 * shim produces RGB888 while the software backbuffer is ARGB8888, so
 * SoftStretch silently fails and full-screen backgrounds (title, credits)
 * stay black. SDL_BlitScaled converts formats.
 */
inline int st_stretch_blit(SDL_Surface* src, const SDL_Rect* srcrect,
                           SDL_Surface* dst, SDL_Rect* dstrect)
{
  if (!src || !dst)
    return -1;
  return SDL_BlitSurfaceScaled(src, srcrect, dst, dstrect, SDL_SCALEMODE_NEAREST) ? 0 : -1;
}

/* SDL_SetAlpha removed — map onto alpha mod + blend mode. */
inline int SDL_SetAlpha(SDL_Surface* surface, Uint32 flag, Uint8 alpha)
{
  if (!surface)
    return -1;
  if (flag & SDL_SRCALPHA)
    {
      SDL_SetSurfaceAlphaMod(surface, alpha);
      SDL_SetSurfaceBlendMode(surface, SDL_BLENDMODE_BLEND);
    }
  else
    {
      SDL_SetSurfaceAlphaMod(surface, 255);
      SDL_SetSurfaceBlendMode(surface, SDL_BLENDMODE_NONE);
    }
  return 0;
}

inline Uint32 st_alpha_flags(SDL_Surface* s)
{
  SDL_BlendMode mode;
  return SDL_GetSurfaceBlendMode(s, &mode) && mode == SDL_BLENDMODE_BLEND ? SDL_SRCALPHA : 0;
}
inline int st_set_color_key(SDL_Surface* s, Uint32 flag, Uint32 key)
{ return SDL_SetSurfaceColorKey(s, (flag & SDL_SRCCOLORKEY) != 0, key) ? 0 : -1; }

/* Icon — implemented in platform backend */
void platform_set_icon(SDL_Surface* icon);
#define SDL_WM_SetIcon(icon, mask) platform_set_icon(icon)

/* Partial screen update — implemented in platform backend */
void platform_update_rect(int x, int y, int w, int h);
inline void SDL_UpdateRect(SDL_Surface* /*surf*/, Sint32 x, Sint32 y, Sint32 w, Sint32 h)
{
  platform_update_rect((int)x, (int)y, (int)w, (int)h);
}

inline void SDL_Flip(SDL_Surface* /*screen*/)
{
  extern void platform_present(bool full_update);
  platform_present(true);
}

inline void SDL_GL_SwapBuffers(void)
{
  extern void platform_present(bool full_update);
  platform_present(true);
}

#else /* ---------------- SDL 1.2 ---------------- */

#include <SDL.h>
#include <SDL_image.h>
#ifndef NOSOUND
#include <SDL_mixer.h>
#endif
#ifndef NOOPENGL
#include <SDL_opengl.h>
#endif

typedef Uint8 ST_KeyState;
inline SDLKey st_key(const SDL_Event& e) { return e.key.keysym.sym; }
inline void st_set_key(SDL_Event& e, SDLKey key) { e.key.keysym.sym = key; }
inline size_t st_read(SDL_RWops* f, void* p, size_t n) { return SDL_RWread(f, p, 1, n); }
inline void st_show_cursor(bool show) { SDL_ShowCursor(show ? SDL_ENABLE : SDL_DISABLE); }
inline bool st_lock(SDL_Surface* s) { return SDL_LockSurface(s) == 0; }
inline SDL_PixelFormat* st_format(SDL_Surface* s) { return s->format; }
inline Uint32 st_alpha_flags(SDL_Surface* s) { return s->flags & (SDL_SRCALPHA | SDL_RLEACCELOK); }
inline int st_bits(SDL_Surface* s) { return s->format->BitsPerPixel; }
inline int st_bytes(SDL_Surface* s) { return s->format->BytesPerPixel; }
#define st_blit SDL_BlitSurface
#define st_map_RGB(s,r,g,b) SDL_MapRGB((s)->format,r,g,b)
#define st_map_RGBA(s,r,g,b,a) SDL_MapRGBA((s)->format,r,g,b,a)
#define st_play_music Mix_PlayMusic
#define st_halt_music Mix_HaltMusic

inline Uint8* ST_GetKeyState(int* numkeys)
{
  return SDL_GetKeyState(numkeys);
}

inline bool st_key_held(const Uint8* keystate, SDLKey key)
{
  if (!keystate)
    return false;
  return keystate[(unsigned)key] != 0;
}

bool st_is_escape_key(SDLKey key);
bool st_is_escape_event(const SDL_Event& event);

inline int st_set_color_key(SDL_Surface* surface, Uint32 flag, Uint32 key)
{
  return SDL_SetColorKey(surface, flag, key);
}

/* SDL1 SoftStretch equivalent of the SDL3 BlitScaled helper above. */
inline int st_stretch_blit(SDL_Surface* src, const SDL_Rect* srcrect,
                           SDL_Surface* dst, SDL_Rect* dstrect)
{
  if (!src || !dst)
    return -1;
  return SDL_SoftStretch(src, (SDL_Rect*)srcrect, dst, dstrect);
}

#endif /* USE_SDL3 */



inline Uint8 st_surface_alpha(SDL_Surface* surface)
{
  if (!surface)
    return 255;
#ifdef USE_SDL3
  {
    Uint8 a = 255;
    SDL_GetSurfaceAlphaMod(surface, &a);
    return a;
  }
#else
  return surface->format->alpha;
#endif
}

/* --- Event helpers (same call sites for SDL1 and SDL3) --- */

inline char st_key_ascii(const SDL_Event& event)
{
  if (event.type != SDL_KEYDOWN && event.type != SDL_KEYUP)
    return 0;
#ifdef USE_SDL3
  {
    /* Prefer SDL_EVENT_TEXT_INPUT in menus; this is a fallback for keycode mapping. */
    SDL_Keycode k = event.key.key;
    SDL_Keymod mod = SDL_GetModState();
    bool shift = (mod & (KMOD_LSHIFT | KMOD_RSHIFT)) != 0;
    bool caps  = (mod & KMOD_CAPS) != 0;

    if (k >= SDLK_a && k <= SDLK_z)
      {
        char c = (char)k;
        if (shift ^ caps)
          c = (char)(c - 'a' + 'A');
        return c;
      }
    if (k >= SDLK_0 && k <= SDLK_9)
      {
        if (!shift)
          return (char)k;
        /* US layout shifted digits — good enough for slot names. */
        static const char shifted[] = { ')', '!', '@', '#', '$', '%', '^', '&', '*', '(' };
        return shifted[k - SDLK_0];
      }
    if (k == SDLK_SPACE)
      return ' ';
    if (k == SDLK_MINUS)
      return shift ? '_' : '-';
    if (k == SDLK_EQUALS)
      return shift ? '+' : '=';
    if (k == SDLK_PERIOD)
      return shift ? '>' : '.';
    if (k == SDLK_COMMA)
      return shift ? '<' : ',';
    if (k == SDLK_SLASH)
      return shift ? '?' : '/';
    if (k == SDLK_SEMICOLON)
      return shift ? ':' : ';';
    if (k >= SDLK_SPACE && k <= SDLK_AT)
      return (char)k;
    return 0;
  }
#else
  if ((event.key.keysym.unicode & 0xFF80) == 0)
    return (char)(event.key.keysym.unicode & 0x7F);
  return 0;
#endif
}

/** True if event is SDL3 text input with a printable first byte. */
inline bool st_event_text_input(const SDL_Event& event, char* out_char)
{
#ifdef USE_SDL3
  if (event.type != SDL_EVENT_TEXT_INPUT)
    return false;
  if (!event.text.text[0])
    return false;
  /* Take first UTF-8 byte only if it is ASCII printable. */
  unsigned char c = (unsigned char)event.text.text[0];
  if (c < 32 || c >= 127)
    return false;
  if (out_char)
    *out_char = (char)c;
  return true;
#else
  (void)event;
  (void)out_char;
  return false;
#endif
}

inline bool st_event_wheel_up(const SDL_Event& event)
{
#ifdef USE_SDL3
  return event.type == SDL_EVENT_MOUSE_WHEEL && event.wheel.y > 0;
#else
  return event.type == SDL_MOUSEBUTTONUP && event.button.button == 4;
#endif
}

inline bool st_event_wheel_down(const SDL_Event& event)
{
#ifdef USE_SDL3
  return event.type == SDL_EVENT_MOUSE_WHEEL && event.wheel.y < 0;
#else
  return event.type == SDL_MOUSEBUTTONUP && event.button.button == 5;
#endif
}

/* Implemented in platform_sdl1.cpp / platform_sdl3.cpp (letterbox-aware). */
void platform_window_to_logical(int* x, int* y);
Uint32 platform_get_mouse_state(int* x, int* y);

inline void st_event_mouse_xy(const SDL_Event& event, int* x, int* y)
{
#ifdef USE_SDL3
  if (event.type == SDL_EVENT_MOUSE_WHEEL)
    {
      platform_get_mouse_state(x, y);
      return;
    }
#endif
  if (event.type == SDL_MOUSEBUTTONDOWN || event.type == SDL_MOUSEBUTTONUP)
    {
      *x = event.button.x;
      *y = event.button.y;
      platform_window_to_logical(x, y);
      return;
    }
  if (event.type == SDL_MOUSEMOTION)
    {
      *x = event.motion.x;
      *y = event.motion.y;
      platform_window_to_logical(x, y);
      return;
    }
  platform_get_mouse_state(x, y);
}


#endif /* SUPERTUX_PLATFORM_CONFIG_H */
