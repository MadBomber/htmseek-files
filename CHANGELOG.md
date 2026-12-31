# Changelog

## 0.1.0 (not released)

- The files plugin of HTMseek as a gem of its own. Until now it was the folder `plugins/files` of the application; its history is kept here.
- What it does is unchanged: the Markdown, text and PDF files of a folder on the server, read as documents of a collection.
- The folder that is never read because it is the plugin's own is now the folder of this gem, where Bundler installed it, and what holds it; it was `plugins/files` of the application. The application's own folder is never read, as before.
- `Htmseek::Files::VERSION`.
- `test/api_names_test.rb`: the plugin and its tests name nothing of the application that is not public.
- `docs/manual.md`: what the plugin adds to HTMseek, for those who use it. It is in the package.
