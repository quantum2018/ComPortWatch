# 参与 ComPortWatch

感谢愿意花时间。这个项目是单人维护的 Windows 桌面工具，下面几条能让交流成本低很多。

## 报告问题

- 先在 Issues 里搜一下，避免重复。
- 使用 [Bug 报告模板](https://github.com/quantum2018/ComPortWatch/issues/new?template=bug_report.yml)，
  活动窗口标题栏末尾有版本号。
- 三类信息缺一不可：**Windows 版本**、**串口芯片型号/驱动版本**、**是否以管理员运行**。
  串口问题的绝大多数差异都出在这三样上。
- 截图可直接拖进输入框；历史日志在 exe 同目录的 `ComPortWatch-history.log`。

## 提交代码

1. Fork 后新开分支：`fix/xxx`、`feat/xxx`、`docs/xxx`。
2. 保持现有风格：2 空格缩进、类型名 `TSomething`、单元文件与类同名。
3. 提交前确认能编译并启动：

   ```bat
   lazbuild ComPortWatch.lpi
   ```

4. PR 描述写清三件事：解决什么问题、怎么验证、影响哪些文件/单元。
5. 界面改动请附截图（中文版一张即可，深色主题）。

## 本地构建

- [Lazarus](https://www.lazarus-ide.org/) 5.0RC1（含 LCL）+ FPC 3.2.2 x86_64
- 只依赖 LCL，不需要额外包
- 命令行：`lazbuild ComPortWatch.lpi`，产物在根目录，中间文件在 `lib\x86_64-win64\`

## 许可与署名

提交的代码按 **MIT** 许可证授权（见 [LICENSE](LICENSE)）。提交 PR 即表示你同意以该许可证发布。
