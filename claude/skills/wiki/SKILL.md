---
name: wiki
description: Read and edit Vladyslav's homelab wiki on tissot - the central record of his devices, network and homelab layout, equipment and inventory (what he owns, where it is, serials, purchases, how things are cabled, hardware quirks). Use when he asks what he has or where something is, about a device's specs or role, or to record, update or remove anything of that kind ("add this to the inventory", "note that the switch moved"), and on your own to look a fact up before asking him about his hardware, or to write down a durable fact about his equipment that you learned during a session.
---

# The homelab wiki

A SilverBullet space: a folder of plain markdown on the phone (tissot's NixOS
guest), `~/data/wiki`. He browses it at https://wiki.faun-castor.ts.net; you
work on the files over ssh. There is no API and no database, the files are
all there is, and the browser picks your changes up within seconds.

```sh
ssh -p 2222 dtissot            # over the tailnet, from anywhere
ssh tissot-nix                 # the same guest by its LAN address, at home
```

On tissot itself the folder is local. If neither way in answers, say so and
stop; do not keep a private copy of a fact to write later.

## Reading

Search before you answer from memory, and before you write, so a fact lands
on the page that already covers it:

```sh
ssh -p 2222 dtissot 'cd ~/data/wiki && git ls-files "*.md"'
ssh -p 2222 dtissot 'cd ~/data/wiki && grep -rin --include="*.md" "ecoflow" .'
ssh -p 2222 dtissot 'cat ~/data/wiki/devices/aorus.md'
```

## Layout

- `index.md`: the front page, with live tables of everything below.
- `devices/<name>.md`: one page per thing with an address or an OS
  (computers, phones, router, switches, the UPS). Tag `device`.
- `inventory/<name>.md`: one page per piece of equipment that is not a
  device (drives, cables, adapters, tools, spares), or one page for a group
  of small identical things with a count. Tag `gear` (not `item`: that is
  SilverBullet's own tag for every list bullet).
- `places/<name>.md`: a room, desk, shelf or box, and what the layout there
  is (what stands where, what is plugged into what). Tag `place`.
- `notes/<topic>.md`: anything else worth keeping (network plan, power
  budget, plans to buy).
- `expenses/<YYYY-MM>.md`: the month's spending, written by `receipts
  report` from Paperless (the receipts skill). Tag `expenses`. Never edit
  these by hand: correct the document in Paperless and the page is
  rewritten.

File names are lowercase with hyphens. A page's name is its path without
`.md`, and that is how pages link to each other: `[[devices/aorus]]`,
`[[places/desk|the desk]]`.

## A page

Structured facts go in the frontmatter, where the tables on `index.md`
query them; everything else is prose and lists under it. Write each
paragraph and each bullet on one line: a line break in the file is a line
break on the page.

```markdown
---
tags: device
kind: desktop
location: "[[places/desk]]"
model: Gigabyte Aorus ...
serial: ...
bought: 2024-03-15
price: 1200 EUR
warranty: 2027-03-15
status: in use
---
# aorus

What it is for, in a sentence or two.

## Hardware
## Connections
## Quirks
```

- `tags` and `status` (`in use`, `spare`, `lent`, `broken`, `sold`) on every
  device and item; the other fields only when known. Leave a field out
  rather than write a guess or `unknown`. Add a new field when a fact will
  be queried, and use the same name on every page.
- Dates are `YYYY-MM-DD`. A count of identical items is `quantity: 4`.
- Say where a fact came from when it is not from him: "per `lsblk` on
  2026-12-03".
- Addresses, ports and what runs where are already in his dotfiles
  (`nix/facts.nix`, `nix/hosts/`). Point there instead of copying; the wiki
  is for what Nix does not describe: the physical things.
- No passwords, tokens or keys, ever. Those live in sops.

A live table, when a page needs one, is a Lua query in `${...}`:

```markdown
${query[[from p = tags.gear where p.status == "spare" select {Item = "[[" .. p.name .. "]]", Model = p.model, Location = p.location}]]}
```

## Writing

Edit the files in place over ssh (a heredoc, `sed`, or copy a file you wrote
locally with `scp -P 2222`), then commit in the same command, with a message
that says what changed in the world, not in the file:

```sh
ssh -p 2222 dtissot 'cd ~/data/wiki && git add -A && git commit -q -m "Move the switch to the shelf under the desk"'
```

- Read the page first and change only what the new fact touches. He edits
  in the browser too; an hourly job commits his edits as "Browser edits",
  so `git add -A` may carry some of his along. That is fine.
- Something he no longer has: set `status: sold` (or `broken`) and say when,
  rather than delete the page, unless he asks for it gone.
- A change that moves a thing touches both ends: the thing's `location` and
  the place page that lists it.
- `git log -p -- <file>` is the history; `git revert` undoes a bad edit of
  yours. Do not rewrite history.

## When

- He asks: do it, and tell him which page.
- On your own: look things up freely. Write only durable facts about his
  equipment that you have verified in the session (a serial read from the
  machine, a drive he says he bought), and mention the write in your reply.
  Not session notes, not work in progress, not anything about how to work
  with him; that is what your own memory is for.
