# Included sample audio

“The review can move to Friday.” is original sample text. The one bundled file
is synthetic speech, not a human recording. It ships with the app and doesn’t
require access to a voice, microphone, network, or speech service.

Made with Carnegie Mellon Flite **2.2** (tag v2.2, commit
e9e2e37c329dbe98bfeb27a1828ef9a71fa84f88), its bundled US-English SLT synthetic
voice, and FFmpeg. The runtime includes only the rendered clip, not Flite software,
source, models, or any training recordings. No third-party words, media excerpts,
Apple voice assets, or user data are in the sample.

- [Flite distribution notice](https://github.com/festvox/flite/blob/v2.2/COPYING)
- [Specific SLT voice notice](https://github.com/festvox/flite/blob/v2.2/lang/cmu_us_slt/cmu_us_slt.c)

Regenerate using the pinned source built with `./configure --with-audio=none` and
`make`; no audio device output is needed.

```sh
bin/flite -voice slt -t 'The review can move to Friday.' -o raw.wav
ffmpeg -i raw.wav -map_metadata -1 -af 'volume=1dB' -c:a pcm_s16le -f caf "Sample sentence.caf"
```

The clip is a derivative of the synthesis output, with +1 dB gain and no cuts.
Below is the SLT voice’s notice for attribution. The attribution does not imply
endorsement by the authors or Carnegie Mellon University.

```text
/*                                                                       */
/*                  Language Technologies Institute                      */
/*                     Carnegie Mellon University                        */
/*                      Copyright (c) 1999-2007                          */
/*                        All Rights Reserved.                           */
/*                                                                       */
/*  Permission is hereby granted, free of charge, to use and distribute  */
/*  this software and its documentation without restriction, including   */
/*  without limitation the rights to use, copy, modify, merge, publish,  */
/*  distribute, sublicense, and/or sell copies of this work, and to      */
/*  permit persons to whom this work is furnished to do so, subject to   */
/*  the following conditions:                                            */
/*   1. The code must retain the above copyright notice, this list of    */
/*      conditions and the following disclaimer.                         */
/*   2. Any modifications must be clearly marked as such.                */
/*   3. Original authors' names are not deleted.                         */
/*   4. The authors' names are not used to endorse or promote products   */
/*      derived from this software without specific prior written        */
/*      permission.                                                      */
/*                                                                       */
/*  CARNEGIE MELLON UNIVERSITY AND THE CONTRIBUTORS TO THIS WORK         */
/*  DISCLAIM ALL WARRANTIES WITH REGARD TO THIS SOFTWARE, INCLUDING      */
/*  ALL IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS, IN NO EVENT   */
/*  SHALL CARNEGIE MELLON UNIVERSITY NOR THE CONTRIBUTORS BE LIABLE      */
/*  FOR ANY SPECIAL, INDIRECT OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES    */
/*  WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN   */
/*  AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION,          */
/*  ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF       */
```
