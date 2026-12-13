class_name BuildInfo

## Which build this is. tools/export_beta.py writes the real values into the
## exported game (and puts "dev" back afterwards). Online, the host turns away a
## guest whose ID differs: different code would desync, so everyone needs the same exe.

const VERSION := "dev"   # shown on the title screen
const ID := "dev"        # a hash of the game's scripts, scenes and data
