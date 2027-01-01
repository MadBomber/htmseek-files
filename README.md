# htmseek-files

**This gem is a plugin for [HTMseek](https://github.com/MadBomber/htmseek)**, a Rails application that reads documents into an [HTM](https://github.com/MadBomber/htm) memory and lets you search them. It adds folders as a source.

With this plugin a collection can have a folder as a source. An administrator gives the full path of a folder on the computer that runs HTMseek, such as `/home/me/notes`. Its files and those of all folders below it are read:

- those ending in `.md`, `.markdown`, `.txt`, `.text` or `.pdf`, and a few other endings of text if the settings say so;
- without following links and without leaving the folder, and never a hidden file or folder;
- each as one document, with the title, date, author and tags of a Markdown file's head (YAML between two lines of dashes);
- PDF files through the program `pdftotext`.

A file that changes replaces its old text and a file that goes is forgotten, unless the source says otherwise. Files that cannot be kept are listed with the reason, and their contents are never part of a message. How to attach a folder, and what to be careful with, is in HTMseek's manual, under *Managing > Folders*.

Its library, `Htmseek::Files`, reads a folder and its files and needs nothing of HTMseek. A plugin that reads other folders of notes can build on it, as [htmseek-obsidian](https://github.com/MadBomber/htmseek-obsidian) does.

What you see of it in HTMseek, field by field, with every limit and every refusal, is in [the manual of this plugin](docs/manual.md).

## Which HTMseek

HTMseek is an application and no gem, so this gem cannot name it as a dependency. Its version says which: the first two numbers are HTMseek's, so 0.4.x is for HTMseek 0.4, and HTMseek does not start with a plugin of another 0.x. The third number is this gem's own. Version 0.4.0 is built against HTMseek 0.4.0 on htm 0.4.1. It uses only what HTMseek's guide lists as public (`docs/writing-plugins/api.md` there), and `test/api_names_test.rb` holds it to that.

It needs Ruby 4.1 or later, as HTMseek does, and no other gem. To read PDF files it needs `pdftotext`, which is part of [Poppler](https://poppler.freedesktop.org):

```sh
brew install poppler            # macOS
sudo apt install poppler-utils  # Debian and Ubuntu
```

Without it each PDF is reported as *pdftotext is not installed*, and the other files are read.

## Installing

HTMseek's own `Gemfile` names this gem, in its group `plugins`. So an installation of HTMseek has it after

```sh
bundle install
```

and there is nothing else to do: **Plugins** in HTMseek lists *Folders*, and **Sources** offers it.

The released versions are on [rubygems.org](https://rubygems.org/gems/htmseek-files), and [CHANGELOG.md](CHANGELOG.md) says what each brought. For one of them in place of this repository the line is `gem "htmseek-files", "~> 0.4.0"`.

To run HTMseek without it, say so: `HTMSEEK_PLUGINS=plugins:-files`. The word `plugins` stands for all that comes with HTMseek. A plugin that needs this one, such as htmseek-obsidian, has to be left out with it. HTMseek's manual has the rest, under *Managing > Plugins*.

## Which folders may be read

Set `HTMSEEK_FILES_ROOTS` on every installation that others can reach: the folders that may be attached, joined with `:`.

```sh
HTMSEEK_FILES_ROOTS=/srv/notes:/home/me/papers
```

Without it an administrator can attach any folder that the account running HTMseek can read. Whatever it says, the system's folders (`/etc`, `/proc`, `/var/lib` and the like), hidden folders, HTMseek's own folder, the folder of this gem, and every folder that holds one of them are never read.

## Settings

An administrator finds them in HTMseek under **Settings > Folders**. Each can be set for one source as well.

| Setting | Default | |
|---|---|---|
| New files each time | 200 | The others come with the next readings |
| Endings of the files | `md, markdown, txt, text, pdf` | `rst`, `org`, `adoc`, `asciidoc` and `tex` can be added, and no others |
| Largest file, in MB | 100 | Larger files are not read; a file of text never beyond 10 MB |
| Date from the file | no | Gives a file that names no date the day it was last changed |

## Working on it

Clone it beside a checkout of HTMseek, and have HTMseek take the plugin from your folder and not from its bundle:

```sh
git clone https://github.com/MadBomber/htmseek.git
git clone https://github.com/MadBomber/htmseek-files.git
cd htmseek
HTMSEEK_PLUGINS=plugins:../htmseek-files bin/dev
```

`plugins` stands for all that comes with HTMseek, its folder `plugins/` and the plugin gems of its bundle. A plugin in a folder is taken before the gem of the same name, so this is HTMseek as it is, with the folders read by your checkout.

### Tests

The tests run inside HTMseek, with HTMseek's gems, as they use its contracts (`Htmseek::Contracts`). They are HTMseek's own tasks, run in its folder and given this one:

```sh
cd ../htmseek
bin/rails "htmseek:test:plugin[../htmseek-files]"                     # this plugin's own tests; no database is needed
bin/rails "htmseek:test:source[files,../htmseek-files]"               # HTMseek's tests with this folder as its only real plugin, and the above
bin/rubocop --config ../htmseek-files/.rubocop.yml ../htmseek-files   # HTMseek's RuboCop, in its style
```

In the owner's workspace the same three are `asgard test_check`, `asgard set_check` and `asgard rubocop_check`, run in this folder; `HTMSEEK_APP` names the checkout of HTMseek for them, and without it `../htmseek` is taken. They are in `.loki`, which belongs to that workspace and needs its shared task files, so it does nothing elsewhere. There is no Rakefile.

The second needs HTMseek's test database. Set it up once, as HTMseek's README says, with a service name of your own so that no real data is touched:

```sh
cd ../htmseek
export HTMSEEK_SERVICE_NAME=htmseekfiles
RAILS_ENV=test bin/rails db:test:prepare htmseek:database
```

One file by itself:

```sh
cd ../htmseek
bundle exec ruby -Ilib ../htmseek-files/test/reader_test.rb
```

The tests read `test/folder`, a made-up folder of notes, and folders of their own below the system's temporary folder. Those of PDF files run with a stand-in for `pdftotext`, and one runs the real program where it is installed.

The tests of HTMseek with this plugin installed, such as what a second reading does with what was changed or taken away, are in `test/installed/`, and the set runs them. Each file there begins with a guard: in a run of this plugin's own tests it is one skipped test, which says so, and it asks for no database.

CI checks HTMseek out at `develop` beside this repository and runs the same three commands, the second without HTMseek's tests in a browser (`HTMSEEK_BROWSER_TESTS=no`): they test nothing of this plugin, and a runner without a graphics card is slow to draw the Graph tab. It runs for every pull request and every push to `main`, once a week, and when it is started by hand, then against any branch of HTMseek (`htmseek_ref`).

## Changing it

HTMseek's `Gemfile.lock` names one revision of this gem; `main` may be ahead of it. A change that needs a change of HTMseek too is proved by starting CI by hand against HTMseek's branch, and is merged here first. HTMseek's manual says how, under *Writing a plugin > The gem*.

htmseek-obsidian is built on this library, and its tests run with the revision of this gem that HTMseek's `Gemfile.lock` names. Before a change of `Htmseek::Files` is merged, run them with your checkout: its `lib` folder first where Ruby looks, and the tests started directly. HTMseek's tasks do not do this: they load HTMseek, with this gem as its bundle has it.

```sh
cd ../htmseek
RUBYLIB=$PWD/lib:$PWD/../htmseek-files/lib bin/rails test ../htmseek-obsidian/test
```

Raise `Htmseek::Files::VERSION` when a change lets the plugin read files that it refused before: only another version number makes the sources ask for those again. A new revision with the same number does not.

## Releasing

A release is `asgard release` in the owner's workspace, on `main`: every quality gate, the package in `pkg/`, the tag `v<version>`, and the push to rubygems.org.
HTMseek's manual has the whole procedure and what HTMseek's `Gemfile` does afterwards, under *Writing a plugin > The gem*.

## Licence

MIT, see [LICENSE](LICENSE).
