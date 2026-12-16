# 七城整修前的工作区快照

包含第一轮新稿、杭州漫游、当时的事件表、程序、工具和审阅页。以下命令在 fatequest 目录执行，解压到临时位置供逐文件比较。

```sh
shasum -a 256 -c archive/seven-cities-2026-12-15/pre-edit.tar.gz.sha256
dest=$(mktemp -d)
tar xzf archive/seven-cities-2026-12-15/pre-edit.tar.gz -C "$dest"
echo "$dest"
```
