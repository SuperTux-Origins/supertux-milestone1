// SPDX-FileCopyrightText: 2000 Bill Kendrick <bill@newbreedsoftware.com>
// SPDX-FileCopyrightText: 2004 Duong-Khang NGUYEN <neoneurone@users.sf.net>
// SPDX-License-Identifier: GPL-3.0-or-later

#include "defines.h"
#include "globals.h"
#include "sound.h"
#include "setup.h"
#include "game_file.h"
#ifdef GP2X
#include <string.h>
#endif

/*global variable*/
bool use_sound = true;    /* handle sound on/off menu and command-line option */
bool use_music = true;    /* handle music on/off menu and command-line option */
bool audio_device = true; /* != 0: available and initialized */

const char * soundfilenames[NUM_SOUNDS] = {
                                       "/sounds/jump.wav",
                                       "/sounds/bigjump.wav",
                                       "/sounds/skid.wav",
                                       "/sounds/distro.wav",
                                       "/sounds/herring.wav",
                                       "/sounds/brick.wav",
                                       "/sounds/hurt.wav",
                                       "/sounds/squish.wav",
                                       "/sounds/fall.wav",
                                       "/sounds/ricochet.wav",
                                       "/sounds/bump-upgrade.wav",
                                       "/sounds/upgrade.wav",
                                       "/sounds/excellent.wav",
                                       "/sounds/coffee.wav",
                                       "/sounds/shoot.wav",
                                       "/sounds/lifeup.wav",
                                       "/sounds/stomp.wav",
                                       "/sounds/kick.wav",
                                       "/sounds/explode.wav",
                                       "/sounds/warp.wav"
                                    };


#include "platform_config.h"

#ifndef GP2X
Mix_Chunk * sounds[NUM_SOUNDS];
#else

#include <mikmod.h>
static MODULE *music=NULL;
static SAMPLE *chunk[NUM_SOUNDS];
static int chunkFlag[NUM_SOUNDS];
#endif

#ifdef USE_SDL3
MIX_Mixer* st_mixer = NULL;
static MIX_Track* music_track;
static MIX_Track* effects[8];

void st_halt_music()
{
  if (music_track)
    MIX_StopTrack(music_track, 0);
}

void st_play_music(MIX_Audio* music, int loops)
{
  SDL_PropertiesID options = SDL_CreateProperties();
  SDL_SetNumberProperty(options, MIX_PROP_PLAY_LOOPS_NUMBER, loops);
  if (!MIX_SetTrackAudio(music_track, music) || !MIX_PlayTrack(music_track, options))
    st_log("[music] playback failed: %s", SDL_GetError());
  SDL_DestroyProperties(options);
}
#endif

/* --- OPEN THE AUDIO DEVICE --- */

int open_audio (int frequency, Uint16 format, int channels, int chunksize)
{
#ifndef GP2X
#ifdef USE_SDL3
  if (!MIX_Init())
    return -1;
  SDL_AudioSpec spec = { (SDL_AudioFormat)format, channels, frequency };
  st_mixer = MIX_CreateMixerDevice(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, &spec);
  if (!st_mixer)
    {
      MIX_Quit();
      return -1;
    }
  music_track = MIX_CreateTrack(st_mixer);
  for (int i = 0; i < 8; ++i)
    {
      effects[i] = MIX_CreateTrack(st_mixer);
      if (!effects[i] || !music_track)
        {
          close_audio();
          return -2;
        }
    }
  const MIX_StereoGains left = { 230.f / 255, 24.f / 255 };
  const MIX_StereoGains right = { left.right, left.left };
  MIX_SetTrackStereo(effects[SOUND_LEFT_SPEAKER], &left);
  MIX_SetTrackStereo(effects[SOUND_RIGHT_SPEAKER], &right);
#else
  if (Mix_OpenAudio( frequency, format, channels, chunksize ) < 0)
    return -1;

  // allocate 16 channels for mixing
  if (Mix_AllocateChannels(8)  != 8)
    return -2;
  
  /* reserve some channels and register panning effects */
  if (Mix_ReserveChannels(SOUND_RESERVED_CHANNELS) != SOUND_RESERVED_CHANNELS)
    return -3;

  /* prepare the spanning effects */
  Mix_SetPanning( SOUND_LEFT_SPEAKER, 230, 24 );
  Mix_SetPanning( SOUND_RIGHT_SPEAKER, 24, 230 );
#endif
#else
  if (drv_oss.Name)  // Valid OSS driver
  {
    if (drv_oss.CommandLine)  // Valid Commandline
    {
      drv_oss.CommandLine("buffer=14,count=2");
    }
    MikMod_RegisterDriver(&drv_oss);
  }
  if (drv_alsa.Name)  // Valid ALSA driver
  {
    if (drv_alsa.CommandLine)  // Valid Commandline
    {
      drv_alsa.CommandLine("buffer=14");
    }
    MikMod_RegisterDriver(&drv_alsa);
  }
  MikMod_RegisterDriver(&drv_nos);

  // register standard tracker
  MikMod_RegisterAllLoaders();

  // Note, the md_mode flags are already set by default
  md_mode |= DMODE_SOFT_SNDFX | DMODE_SOFT_MUSIC;

   if (MikMod_Init(""))  // Command paramenters are ignored as all drivers are registered
  {
    printf("mikmod init war fürn arsch\n");
    return 1;
  }

  load_sounds();

  // get ready to play
  MikMod_EnableOutput();
  md_volume =64;
  md_sndfxvolume = 64;
  //md_musicvolume = md_sndfxvolume = 64;

  use_sound = true;
  audio_device=true;

#endif
  return 0;

}

/* --- CLOSE THE AUDIO DEVICE --- */

void close_audio( void )
{
#ifndef GP2X
  if (audio_device) {
#ifdef USE_SDL3
    MIX_DestroyMixer(st_mixer);
    st_mixer = NULL;
    music_track = NULL;
    MIX_Quit();
#else
    Mix_UnregisterAllEffects( SOUND_LEFT_SPEAKER );
    Mix_UnregisterAllEffects( SOUND_RIGHT_SPEAKER );
    Mix_CloseAudio();
#endif
  }
#else
  int i;
  if (! audio_device) return;

  MikMod_DisableOutput();
  Player_Stop();
  MikMod_Update();

  if (music) {
	  Player_Free(music);
	  music = NULL;
  }

  for ( i=0 ; i<NUM_SOUNDS ; i++ ) {
    if ( chunk[i] ) {
      Sample_Free(chunk[i]);
	}
  }

  MikMod_Update();
  MikMod_Exit();
#endif
}
#ifdef GP2X
void updateSound ( void ) {
  if (! audio_device) return;
  MikMod_Update();
}
#endif


/* --- LOAD A SOUND --- */

Mix_Chunk* load_sound(const std::string& file)
{
  if(!audio_device)
    return 0;

  Mix_Chunk* snd = 0;
  {
    SDL_RWops* rw = open_game_file(file);
    if (rw)
#ifdef USE_SDL3
      snd = MIX_LoadAudio_IO(st_mixer, rw, true, true);
#else
      snd = Mix_LoadWAV_RW(rw, 1);
#endif
  }

  if (snd == 0)
    st_abort("Can't load", file);

  return(snd);
}
#ifdef GP2X
static void load_sounds() {
  int i;
  std::string name;
  char file[100];

  for ( i=0 ; i<NUM_SOUNDS ; i++ ) {
    name = datadir + soundfilenames[i];
    printf("loading: %s\n",name.c_str());
    snprintf(file,sizeof(file),"%s",name.c_str());
    if ( NULL == (chunk[i] = Sample_Load(file)) ) {
      fprintf(stderr, "Couldn't load: %s\n", file);
      use_sound = 0;
      return;
    }
    chunkFlag[i] = 0;
  }

  // reserve voices for sound effects
  MikMod_SetNumVoices(-1, 4);
}
#endif


/* --- PLAY A SOUND ON LEFT OR RIGHT OR CENTER SPEAKER --- */

void play_sound(Mix_Chunk * snd, enum Sound_Speaker whichSpeaker)
{
  /* this won't call the function if the user has disabled sound
   * either via menu or via command-line option
   */
  if(!audio_device || !use_sound)
    return;

#ifdef USE_SDL3
  int channel = whichSpeaker;
  if (channel == SOUND_CENTER_SPEAKER)
    {
      channel = SOUND_RESERVED_CHANNELS;
      while (channel < 8 && MIX_TrackPlaying(effects[channel]))
        ++channel;
    }
  if (channel < 8 && snd && MIX_SetTrackAudio(effects[channel], snd))
    MIX_PlayTrack(effects[channel], 0);
#else
  Mix_PlayChannel( whichSpeaker, snd, 0);

  /* prepare for panning effects for next call */
  switch (whichSpeaker) {
    case SOUND_LEFT_SPEAKER:
      Mix_SetPanning( SOUND_LEFT_SPEAKER, 230, 24 );
      break;
    case SOUND_RIGHT_SPEAKER:
      Mix_SetPanning( SOUND_RIGHT_SPEAKER, 24, 230 );
      break;
    default:  // keep the compiler happy
      break;
  }
#endif
}

#ifdef GP2X
void play_chunk(int idx) 
{
    int cid;
//  if (use_sound) return;
     cid = Sample_Play (chunk[idx], 0, 0);
  Voice_SetPanning(cid, PAN_CENTER);
  Voice_SetVolume(cid, 1000);
}
#endif


void free_chunk(Mix_Chunk *chunk)
{
#ifdef USE_SDL3
  MIX_DestroyAudio(chunk);
#else
  Mix_FreeChunk( chunk );
#endif
}

void sound_volume ( int vol )
{
#ifndef GP2X
    static int volume = 10;
    
    if ( vol == 1 ) volume-=5;
    else if ( vol == 2 ) volume+=5;
#ifdef USE_SDL3
    volume = SDL_clamp(volume, 0, 128);
    if (st_mixer)
      for (int i = 0; i < 8; ++i)
        MIX_SetTrackGain(effects[i], volume / 128.f);
#else
    Mix_Volume(-1,volume);
#endif
#endif
}
#ifdef GP2X
void increaseSoundVolume(void)
{
	if (md_volume > (256 - 13)) md_volume =  256;
	else md_volume += 13;
}

void decreaseSoundVolume(void)
{
	if (md_volume < 13) md_volume = 0;
	else md_volume -= 13;
}
#endif

#ifdef __EMSCRIPTEN__
#include <emscripten.h>

/* Called from the HTML shell when the main loop is frozen/resumed so music
   and sound effects stop with the game (pauseMainLoop alone does not). */
extern "C" EMSCRIPTEN_KEEPALIVE void
st_emscripten_audio_pause(void)
{
  if (!audio_device)
    return;
  MIX_PauseAllTracks(st_mixer);
}

extern "C" EMSCRIPTEN_KEEPALIVE void
st_emscripten_audio_resume(void)
{
  if (!audio_device)
    return;
  MIX_ResumeAllTracks(st_mixer);
}
#endif /* __EMSCRIPTEN__ */
