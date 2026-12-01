a `command_list.txt` file containing all the commands user wants to track.

example:

`command_list.txt`
git commit -m 

--- More other commands ---

now we will pipe this file with fzf:

cat -n command_list.txt | fzf

this will show all the commands from the command_list.txt file.

user can add new commands by editing the command_list.txt file

I want it's output to be added to the current command (make sure to remove the line number caused by cat -n) when I press enter

### why am I showing the numbers (cat -n)?
In case if I added a buggy command in my command_list.txt file I can easily track it with its line no.
the line number should used only be for suggesitions not in the command itself (when I press Enter)


I want a way to trigger it instead of always typing that long command

vscode has ctrl spacebar to toggle suggesitions so we can do something similar [not sure decision pending].
or should we trigger it by default? user can press `esc` stop showing the suggesitions.


1st we need to uninstall the `intellishell` program I installed previously to avoid clashing.


