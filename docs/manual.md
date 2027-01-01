# Folders in HTMseek: manual

This plugin adds one kind of source: a folder on the computer that runs HTMseek. Its Markdown, plain text and PDF files, and those of all folders below it, become documents of a collection. It also adds two things to narrow a search by, **Folder** and **Authors**, a column of **Tags** in the search, and a section of settings.

It reads files only. It does not watch a folder for changes between readings, it does not read Word files, pictures or scans, and it does not recognise letters in pictures.

What holds for every source (schedules, readings that miss too much, forgetting, the steps the models take) is in HTMseek's manual, on the page *Sources*. This appendix says what this plugin adds.

HTMseek's manual is the folder `docs/` of [its repository](https://github.com/MadBomber/htmseek); the pages named here are pages of it.

## What it needs

- **A folder that the server can read.** The folder is on the computer that runs HTMseek, or on a disk mounted there. The account that runs HTMseek must have the right to read it.
- **macOS or Linux.** On Linux the plugin needs `/proc`. Without it a reading fails with *This system cannot tell where an opened file is; /proc is needed*.
- **`pdftotext` for PDF files.** It is part of Poppler (`brew install poppler` on macOS, `sudo apt install poppler-utils` on Debian and Ubuntu). It must be found through the `PATH` of the account that runs HTMseek. Without it the other files are still read, and each PDF is reported as *pdftotext is not installed*.
- **No network, no key, no other plugin.**

## Before you attach a folder

Every file with a listed ending in the folder, and in all folders below it, is stored in the collection and goes to the models. In a public collection, visitors can find and read it. Attach only what everybody who sees the collection may read.

Do not attach a folder that people you do not trust can write to. What they put there is read and shown.

## Which folders may be attached

The installation decides this with the environment variable `HTMSEEK_FILES_ROOTS`: the folders that may be attached, joined with `:`.

```sh
HTMSEEK_FILES_ROOTS=/srv/notes:/home/ann/papers
```

With it, only these folders and folders below them can be attached or read. Without it, or with an empty value, an administrator can attach any folder that the account running HTMseek can read, apart from those in the next list. At a reading, a folder named in the variable that is not there allows nothing.

Whatever the variable says, these are never read:

- a path with a hidden part (a name that begins with a dot, such as `.ssh`) or with `..` in it;
- `/etc`, `/proc`, `/sys`, `/dev`, `/run/secrets`, `/root`, `/var/lib`, `/var/log`, `/var/db`, `/var/root`, `/private/etc`, `/private/var/db`, `/private/var/log`, `/private/var/root`, `/opt/homebrew/var`, `/usr/local/var`, and everything inside them;
- HTMseek's own folder, and the folder this plugin is installed in;
- every folder that holds one of the folders of the last two points. So `/`, `/var` and `/usr/local` cannot be attached, and neither can your home folder when HTMseek is installed inside it. A folder that holds hidden folders can be attached; what is hidden in it is not read.

The path you type is judged by its words when you save the source. At every reading it is judged again by where it really leads, with links followed. So a folder can be accepted in the form and refused at the reading.

| The form or the reading says | Meaning |
|---|---|
| *Give the full path of a folder, such as /home/me/notes.* | The path does not begin with `/`. |
| *Hidden folders are never read, nor a path with .. in it.* | A part of the path begins with a dot. |
| *This folder is never read: it is the system's or the application's, or holds one of these.* | It is in the list above. |
| *Only folders below those that the installation allows can be read.* | It is not below a folder of `HTMSEEK_FILES_ROOTS`. |

In the form these stand after the word *Folder*, such as *Folder: Give the full path of a folder, such as /home/me/notes.*

## Attaching a folder

Open **Sources**, press **Attach a source** and choose **Folder**. The form has these fields:

| Field | What it means | Starts as |
|---|---|---|
| **Name** | Your name for the source. | empty |
| **Folder** | The full path of the folder on the server. Under it stands: *The full path of a folder on the server, such as /home/me/notes. Hidden files and links are not read. Whether it is there is seen when it is read.* | empty |
| **Read it** | How often the folder is looked at. The shortest choice is *every 5 minutes*. | *every 5 minutes* |
| **New documents each time, at most** | How many new files one reading takes. From 1 to 10,000. Under it stands: *New files taken in one reading. The others come with the next ones.* | 200 |
| **For this source only** | The settings below, for this folder alone, and those that HTMseek gives every source. An empty field means what the Settings page says. | empty |

Press **Add and read it**. Whether the folder exists is not checked when you save. If it does not, the first reading says so.

One collection cannot have the same folder twice. `/srv/notes` and `/srv/notes/` are the same folder.

## Settings

An administrator finds them under **Settings**, in the group **Sources**, section **Folders**. The Settings page lists each by its key. The form of one source shows them by their title: the first as the field **New documents each time, at most**, the other three under **For this source only**. All four can be set for one source.

| Title in the form | Key on the Settings page | Default | Limits |
|---|---|---|---|
| New files each time | `limit` | 200 | 1 to 10,000 |
| Endings of the files | `endings` | `md, markdown, txt, text, pdf` | only the ten endings below |
| Largest file, in MB | `largest_mb` | 100 | 1 to 100 |
| Date from the file | `file_dates` | Off | On or Off |

**Endings of the files.** Write them with commas or blanks between them, with or without a dot, in large or small letters. Besides the five defaults you can add `rst`, `org`, `adoc`, `asciidoc` and `tex`. No other ending is ever read. If the list holds another one, the whole folder is not read, and the reading says, for example: *Files ending in .docx are never read; take that out of the endings. Read are md, markdown, txt, text, pdf, rst, org, adoc, asciidoc, tex.* A file whose ending you take out of the list counts as deleted.

**Largest file, in MB.** A larger file is not read. This limit is for PDF files in practice: a file of text is never read beyond 10 MB, whatever the setting says. With a setting below 10, text files have that lower limit too.

**Date from the file.** When it is on, a file that names no date gets the day it was last changed. Changing this setting makes the next reading look at every file again.

The section also holds the settings that HTMseek gives every kind of source, such as what happens when a document changes or is deleted. Those are in HTMseek's manual.

## What is read

| | |
|---|---|
| Files | Those with a listed ending, in the folder and all folders below it. Large and small letters in the ending are the same: `NOTES.MD` is read. |
| Left out | Files and folders whose names begin with a dot. Folders named `lost+found`. Links: none is followed, so nothing outside the folder is read. Names that are not valid UTF-8. |
| Order | The newest files first, by their time of change. |
| Encodings | UTF-8 and UTF-16. What is neither is read as Windows-1252 (Latin-1). |
| Size of the tree | At most 50,000 files with a listed ending, 10,000 folders, 200,000 names of any kind that are not hidden, and folders 32 deep below the attached one. |

A folder that is larger than that is not read at all. The reading fails with a sentence such as *The folder holds more than 50000 files; attach folders within it instead* or *The folder goes deeper than 32 folders; attach folders within it instead*.

Each file is one document. The same file name in two folders is two documents. A file that is renamed or moved is one deleted document and one new one.

Names with accents are kept in one way of writing (composed, NFC), so the same folder gives the same documents on macOS and on Linux. Where two names in one folder differ only in how their accents are written, neither is read. The two are one name once the accents are written alike, so they are listed once, as in doubt, with the words *another name here differs only in how its accents are written; rename one*.

## Title, date, author and tags

Files ending in `md` or `markdown` are read as Markdown. Such a file may begin with a head of YAML between two lines of dashes:

```markdown
---
title: Ferns in shade
date: 2026-03-04
author: Ann Lee
tags: [plants, shade]
---

Ferns like shade.
```

| Of a document | Comes from |
|---|---|
| Title | `title` in the head. Else the first heading (a line that begins with `#`) outside of code. Else the name of the file without its ending. At most 300 characters. |
| Date | `date` in the head: a date, or a text that begins with one as `2026-03-04`. Else none, unless **Date from the file** is on. |
| Author | `author` or `authors` in the head, one name or a list. The first 50 are kept. |
| Tags | `tags` or `tag` in the head: a list, or one text with commas or blanks between the tags. A `#` in front is dropped. The first 100 are kept. |
| Text | What follows the head. A first line that is a heading and says the title is left out, as the title is stored before the text. |

The keys of the head may be written in large or small letters. The head is not read, and stays in the text, when it is not keys and values in valid YAML, is larger than 64 KB, or uses YAML's references (`*name`) or asks for objects of a program. A value that YAML reads as a symbol, such as `icon: :star`, is one of these: put quotes around it. The document then has no title, date, author or tags from it.

All other files are read as plain text: `txt`, `text`, `rst`, `org`, `adoc`, `asciidoc`, `tex`, and the text of a PDF. Their title is the name of the file without its ending. They have no author and no tags, and no date unless **Date from the file** is on.

In every file, line ends are made alike and control characters are dropped. A page break becomes an empty line.

## What you see in the search

All of this is offered in a collection that has a folder for a source.

**Folder.** A list beside the results of **Search** to narrow by: the folder a file is in, below the one you attached, such as `garden` or `garden/beds`. A file directly in the attached folder has none.

**Authors.** A list beside the results to narrow by: the names from `author` and `authors`. With the plugin `htmseek-authors` they are in the **People** panel of a search instead, which counts persons, however their names are written.

**Tags.** The tags of the heads are tags of the documents, as they are written. **Search** counts them in a column named **Tags**. A tag with a slash has levels: `plants/shade` is `shade` below `plants`. A tag that you take out of a file leaves the document at the next reading that sees the change. These tags are kept apart from the tags that the models make.

The drawer of a document shows its folder and its authors too.

The texts of a folder are treated as Markdown: the drawer draws headings, lists and emphasis, and the passage under a result shows the words without the signs. This holds for every file of a folder, also for plain text files and PDF files.

## PDF files

A PDF is handed to `pdftotext`, and what the program writes is the text of the document. The program gets the bytes of that one file and nothing else. It has 60 seconds for a file.

| The source's page says | Meaning | What to do |
|---|---|---|
| *pdftotext is not installed* | The program is not found. | Install Poppler. The PDF files are read at the next reading after that. |
| *pdftotext cannot read it; it may be damaged or locked* | The program ended with an error. A file on which it worked for 60 seconds of processor time is stopped by the system and is reported like this too. | Open the file yourself; repair it or take the lock off. The file is tried again when it has changed, and after 30 days. |
| *pdftotext took longer than 60 seconds* | The program was stopped. | The file is tried again later. |
| *its text is larger than 10 MB* | The PDF holds more text than is kept of one file. | Split the file. As it is, it is tried again after 30 days. |
| *no text in it* | The PDF has no text, as a scan has. | Nothing is read from pictures of pages. |

`pdftotext` reads files that nobody has checked, with the rights of the account that runs HTMseek. Keep Poppler up to date.

## The first reading, and the ones after

A reading needs no network. It walks through the whole folder, compares each file with what it knew, and takes the newest new files, up to **New documents each time, at most**. With the defaults that is 200 files every 5 minutes, so a folder of 2,000 files is stored after ten readings, if nothing else limits them. What a reading does not take is counted as *left for the next time*.

A file counts as changed when its size or its time of change differs, to the nanosecond. A change that keeps both is not noticed. A reading of a folder where nothing changed opens no file.

HTMseek itself limits one reading in time and in megabytes of text, and the models then read each stored document step by step. Both are the same for every source: see HTMseek's manual, the pages *Sources* and *Settings and models*.

Pressing **Read now** reads the folder at once.

## Changed and deleted files

A folder starts with these choices: a changed file **replaces** its old text, and a deleted file is **forgotten**. You can choose otherwise for one source, or for all folders in the settings. HTMseek's manual says what each choice does, and when it asks before it forgets many documents at once.

A file that has lost its text, such as a note that was emptied, is handled as a deleted one.

## Files that are not taken

The page of a source lists them under *documents not taken*, each with a kind and a reason. The contents of a file are never part of a reason.

| Reason | Meaning |
|---|---|
| *no text in it* | The file is empty, or has a head and nothing else. |
| *it is not a text file* | It holds a NUL byte, as a program or a picture does. |
| *it is larger than 10 MB*, *it is larger than 100 MB* | It is over the limit for its kind: text or PDF. The number follows the setting. |
| *it may not be read* | The account that runs HTMseek lacks the right. Listed as *In doubt*. |
| *The file cannot be read (EIO)* | The system refused to open it; the word in brackets is the system's name for the error. |
| *it was changed while it was read* | It was replaced during the reading. It is not taken for deleted, and is read later. |
| *it has another name elsewhere, so where it is cannot be told* | The file has a second hard link, and the system named it by the other one. |
| the reasons of `pdftotext` | See **PDF files**. |

A file with nothing to keep is remembered, and is not opened again until it has changed. After 30 days it is tried once more all the same.

**After an update of the plugin.** After an update that brings another version of the plugin, each source of this kind asks once more, at its next reading, for what it could not take before.

## When the reading fails, or nothing is taken for deleted

The whole reading fails, and nothing is changed, with one of these sentences:

| Sentence | Meaning |
|---|---|
| *There is no folder at this path* | The folder is not there, such as a disk that is not mounted. |
| *This path is not a folder* | The path names a file. |
| *The folder may not be read (EACCES)*, *The folder cannot be read (EACCES)* | The account that runs HTMseek lacks the right. |
| *The folder is gone* | It went away during the reading. |
| the sentences about size, endings and allowed folders | See above. |

HTMseek tries again by itself; its manual says when.

Some things leave the reading whole but make it incomplete. HTMseek then cannot know what is gone, and **nothing of the whole source is taken for deleted** until it is mended. The source's page lists the folder as *In doubt*, with one of these, each ending in *so nothing of this source is taken for deleted*:

- *this folder may not be read (EACCES)*: a folder inside the attached one. Give the right to read it, or move it out.
- *this is an empty folder on another disk*: an empty folder that is on another disk than the attached one, such as a mounted disk that shows nothing.
- *this folder changed while it was listed*.
- *a name in this folder may not be looked at (EACCES)*.

The attached folder itself is written `./` there. At most ten such folders are named.

Take care with a disk that is mounted inside the attached folder. When it is not mounted, what is left is an empty folder on the same disk as the attached one, or none, and that is not recognised: its files look deleted. Attach such a disk as a source of its own, or choose to keep what is deleted.

## Removing the source, or leaving the plugin out

**Removing a folder.** The names of files mean something in their folder only, so the documents go with the source. Before you press **Remove the source**, the page says: *Its N documents will be removed with it, from the memory too.*

**Leaving the plugin out.** HTMseek runs without it when it is started with `HTMSEEK_PLUGINS=plugins:-files`. The Obsidian plugin needs this one, so it has to be left out too: `HTMSEEK_PLUGINS=plugins:-files:-obsidian`. Otherwise HTMseek does not start and says *htmseek-obsidian needs the plugin files, which is not installed. Install htmseek-files (docs/managing/plugins.md says how), or take htmseek-obsidian out.*

While the plugin is left out, the top of the **Plugins** page and of the **Sources** page says: *htmseek-files is installed and not loaded: HTMSEEK_PLUGINS leaves it out (-files). Its sources are not read.* The folders stay attached and show *plugin not installed* where the next reading would stand. Their documents stay in the collection. The columns **Folder**, **Author** and **Tags** are not offered, and the texts are shown as plain text. When the plugin is loaded again, the sources are read again.

## Known gaps

- Only the ten endings named above are read. No setting adds another.
- Scans and other PDF files without text give no document. There is no recognition of letters in pictures.
- Plain text files and PDF files have no author and no tags, and their title is always the file name.
- The first heading counts as a title only when it is written with `#`. A heading that is underlined with `===` or `---` does not.
- Every text of a folder is drawn as Markdown, also that of a plain text file or a PDF.
- A change to a file that keeps its size and its time of change is not noticed.
- A file reached through a hard link cannot be told from a file of the folder. A hard link in the folder gives away a file from elsewhere on the same disk.
- A folder is looked at on its schedule only, at the soonest every 5 minutes. Nothing is read the moment a file is saved.
