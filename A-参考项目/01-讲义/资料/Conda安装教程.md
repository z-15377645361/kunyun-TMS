在资料中，找到`Miniconda3-py313_26.1.1-1-Windows-x86_64.exe`文件，进行安装：（**以管理员身份打开**）

![](https://cdn.nlark.com/yuque/0/2025/png/27683667/1764337434255-42cdd4b7-6f03-41d2-9001-38d12c866322.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2025/png/27683667/1764337452946-a549c130-0827-4700-8f90-d1d1ba23bd24.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2025/png/27683667/1764337468389-38f34b4e-871c-452c-be55-ea205042bc67.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2025/png/27683667/1764337485313-11a9ae08-e1fa-431c-903a-e53774d769f6.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

安装完成：

![](https://cdn.nlark.com/yuque/0/2025/png/27683667/1764337551305-36513d52-e44b-4b90-b9cb-48ed61d82c1a.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2025/png/27683667/1764337571138-83ddace2-272a-4c78-b72e-fa4e22e00e9b.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

设置系统环境变量：

![](https://cdn.nlark.com/yuque/0/2025/png/27683667/1764337785907-b2badcb0-84b5-4949-96f3-bfc670880d35.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_31%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2025/png/27683667/1764337819223-5ff5652c-a77b-4fe5-95bc-a5abf9b0a69c.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

测试conda命令是否可用：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1788784629205-9ce949c5-59a3-4b14-88a7-99de29b27431.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_17%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

测试结果，是可以正常输出版本信息，说明已经安装成功。

为了安装软件包时下载更快一些，需要设置国内镜像地址：（中科大开源软件镜像站地址）

```
conda config --add channels https://mirrors.ustc.edu.cn/anaconda/cloud/conda-forge
conda config --add channels https://mirrors.ustc.edu.cn/anaconda/pkgs/free
conda config --add channels https://mirrors.ustc.edu.cn/anaconda/pkgs/main
conda config --set show_channel_urls yes


#查看添加的镜像命令
conda config --show channels
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1788836275088-e3dcc357-eb22-45a0-b38b-d96df49df2c4.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_33%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

conda常用命令：

```
# 查看所有环境
conda env list

# 激活环境
conda activate xxxx

# 禁用当前环境
conda deactivate

# 删除环境（如需要）
conda remove --name xxxx --all
```

另外，需要将pip的源设置成阿里云源：

```
文件：C:\Users\42084\AppData\Roaming\pip\pip.ini
注意：这个文件路径需要改成你自己的路径，上面给的路径是一个参考，如果找不到，借助AI工具查找，让AI工具帮你修改。

内容如下：

[global]
index-url = https://mirrors.aliyun.com/pypi/simple/
trusted-host = mirrors.aliyun.com
```


