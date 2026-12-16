# 整修前快照

2026-12-15 从工作区直接归档，包含当时尚未提交的杭州漫步等修改。保存 content 全部双语稿和表、tools/lore 旧生产脚本、core、game 与旧审阅页。旧脚本可能覆盖经编辑的正文，不要用它们重建全库。正式编译只用 tools/lore/story.mjs build。

在 fatequest 下执行以下命令。先解到独立目录，按需比较和恢复单个文件，避免覆盖新的工作。

```sh
shasum -a 256 -c archive/narrative-2026-12-15/pre-edit.tar.gz.sha256
dest=$(mktemp -d)
tar xzf archive/narrative-2026-12-15/pre-edit.tar.gz -C "$dest"
echo "$dest"
```
