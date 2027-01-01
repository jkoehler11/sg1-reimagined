# Where things come from

Apart from the picture of the Earth and the fonts none of this is in the repository: the tools fetch it or make it from your own copy of the game, into folders that git ignores.

| What | From | Licence |
|---|---|---|
| Shape of the heads, their mouths, teeth, eyelids and expressions | [ICT FaceKit](https://github.com/USC-ICT/ICT-FaceKit), USC Institute for Creative Technologies | MIT (below) |
| Skin of the heads: pores, stubble and small differences in colour | "Infinite, 3D Head Scan" by Lee Perry-Smith, www.triplegangers.com, [as kept with three.js](https://github.com/mrdoob/three.js/tree/r160/examples/models/gltf/LeePerrySmith). Changed: laid on other heads, recoloured, made even | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| Stone, earth, bark, metal, plants | [Poly Haven](https://polyhaven.com) | CC0 |
| Finding the points of a face in a picture (only while the heads are made) | [MediaPipe Face Landmarker](https://ai.google.dev/edge/mediapipe/solutions/vision/face_landmarker), Google | Apache 2.0 |
| The Earth from space | [AS17-148-22727](https://en.wikipedia.org/wiki/The_Blue_Marble), the crew of Apollo 17, NASA | public domain |
| Letters on signs, badges and boxes (`assets/fonts`, each with its licence) | [Noto Sans](https://fonts.google.com/noto), [DejaVu Sans](https://dejavu-fonts.github.io), [Nimbus Sans Narrow](https://github.com/ArtifexSoftware/urw-base35-fonts) by (URW)++ | OFL 1.1; DejaVu licence; AGPL 3 with an exception for documents |
| Engine | [Godot](https://godotengine.org) | MIT |
| Larger pictures | [Real-ESRGAN](https://github.com/xinntao/Real-ESRGAN) | BSD 3-Clause |

The heads are mixed from many scans. For O'Neill, Carter, Daniel, Teal'c, Hammond, Walter and Dr. Fraiser the mix was chosen by measuring pictures of the series: where eyes, nose, mouth, jaw and brows lie.
Nothing of those pictures is in the game, and they are not in the repository; the measurements, which are only numbers, are (`assets/`). The other four go by human proportions and by what the game of 2005 modelled.

## ICT FaceKit

MIT License. Copyright (c) 2020 USC Institute for Creative Technologies

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
