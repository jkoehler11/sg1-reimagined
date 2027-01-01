/** The missions that can be chosen (CHOICE in tools/build.py). The start of the story is always built: its rooms and people are needed by the others. */
export interface Mission { number: number; name: string; text: string }

export const START = ['Prologue and tutorial', '1. Replicator Attack', '2. The first piece', '5. Reetou Infiltration', 'Crystal Cave']
export const MISSIONS: Mission[] = [
  { number: 3, name: 'The Silent Ship', text: 'An Asgard laboratory that no longer answers' },
  { number: 4, name: 'The second piece', text: 'Cover the Humvee from the heights' },
  { number: 6, name: 'The Alpha Site', text: 'The refuge has to be emptied before it falls' },
  { number: 7, name: 'The third piece', text: 'An abandoned city and its catacombs' },
  { number: 8, name: 'Siege of Hebridan', text: 'A city of towers under a mothership' },
  { number: 9, name: 'The Free Jaffa', text: 'A hidden camp of rebels has been found' },
  { number: 10, name: 'Kelowna Invasion', text: 'Its depots and mines are under attack' },
  { number: 11, name: 'Aboard the Ha’tak', text: 'Through the inside of a mothership' },
  { number: 12, name: 'The Shipyard', text: 'Into the shipyard of Anubis' },
  { number: 13, name: 'Attack on the Tok’ra Base', text: 'The tunnels of the Tok’ra are falling' },
  { number: 14, name: 'Looking for Grey', text: 'And the Haaken are not far' },
  { number: 15, name: 'The Moon Base', text: 'Undo what Anubis has built on the moon' },
  { number: 16, name: 'Beta Site Evacuation', text: 'Get everybody out' },
  { number: 17, name: 'Attack on the SGC', text: 'The troops of Anubis are in the mountain' },
  { number: 18, name: 'Countdown', text: 'Win the base back before time runs out' },
  { number: 19, name: 'Assault on Tartarus', text: 'The fortress of Anubis' },
  { number: 20, name: 'Retrieving the Artifact', text: 'Back on the world of the shipyard' },
  { number: 21, name: 'The Haaken Ship', text: 'The end of the Haaken' },
]
