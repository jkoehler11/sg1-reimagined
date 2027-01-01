/** Pictures out of the game, made with the game itself (../shots.sh). */
export interface Shot { file: string; title: string; text: string }

export const SHOTS: Shot[] = [
  { file: 'flagship', title: 'The Alliance', text: 'Anubis brings his fleet, in a prologue that the disc never had.' },
  { file: 'jungle', title: 'SG-1 in the field', text: 'Your team follows, covers you and answers to orders.' },
  { file: 'burst', title: 'Stargate Command', text: 'Seven chevrons, and the way is open.' },
  { file: 'queen', title: 'Replicators', text: 'A mission that was never on the disc: Thor’s ship is overrun.' },
  { file: 'temple', title: 'A new world', text: 'Every plant, rock and wall is made anew from free scans.' },
  { file: 'briefing', title: 'Thor calls', text: 'The recorded talks are played out, face to face.' },
  { file: 'kheb', title: 'O’Neill and Teal’c', text: 'The whole team is with you, mission after mission.' },
  { file: 'control', title: 'The control room', text: 'Behind the glass, the gate is dialled.' },
  { file: 'hatak', title: 'Ha’tak', text: 'Ships and worlds are built anew, down to the lit windows.' },
  { file: 'tealc', title: 'Teal’c', text: 'New faces that speak and look at whom they talk to.' },
  { file: 'ruins', title: 'By moonlight', text: 'Light, shadow and mist for the card you have.' },
  { file: 'anubis', title: 'Anubis', text: 'All that is under the hood is smoke.' },
]
export const at = (file: string) => `/shots/${file}.jpg`
