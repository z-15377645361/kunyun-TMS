// ===== 一级转运中心 OLT =====
MERGE (n:OLT {bid: 8001})
SET n.name = "北京市转运中心", n.address = "北京市转运中心", n.location = point({latitude:39.904179, longitude:116.407387});
MERGE (n:OLT {bid: 8002})
SET n.name = "上海市转运中心", n.address = "上海市转运中心", n.location = point({latitude:31.230525, longitude:121.473667});
MERGE (n:OLT {bid: 8003})
SET n.name = "南京市转运中心", n.address = "南京市转运中心", n.location = point({latitude:32.059344, longitude:118.796624});
MERGE (n:OLT {bid: 8004})
SET n.name = "太原市转运中心", n.address = "太原市转运中心", n.location = point({latitude:37.870451, longitude:112.549656});
MERGE (n:OLT {bid: 8005})
SET n.name = "郑州市转运中心", n.address = "郑州市转运中心", n.location = point({latitude:34.745551, longitude:113.624321});

// ===== OLT 干线关系 =====
MATCH (a:OLT {bid:8001}), (b:OLT {bid:8002})
MERGE (a)-[r1:IN_LINE]->(b) SET r1.cost = 10684.9
MERGE (a)<-[r2:OUT_LINE]-(b) SET r2.cost = 10684.9;
MATCH (a:OLT {bid:8001}), (b:OLT {bid:8003})
MERGE (a)-[r1:IN_LINE]->(b) SET r1.cost = 8993.1
MERGE (a)<-[r2:OUT_LINE]-(b) SET r2.cost = 8993.1;
MATCH (a:OLT {bid:8003}), (b:OLT {bid:8002})
MERGE (a)-[r1:IN_LINE]->(b) SET r1.cost = 2699.4
MERGE (a)<-[r2:OUT_LINE]-(b) SET r2.cost = 2699.4;
MATCH (a:OLT {bid:8004}), (b:OLT {bid:8005})
MERGE (a)-[r1:IN_LINE]->(b) SET r1.cost = 3609.7
MERGE (a)<-[r2:OUT_LINE]-(b) SET r2.cost = 3609.7;
MATCH (a:OLT {bid:8005}), (b:OLT {bid:8003})
MERGE (a)-[r1:IN_LINE]->(b) SET r1.cost = 5659.7
MERGE (a)<-[r2:OUT_LINE]-(b) SET r2.cost = 5659.7;

// ===== 北京片区 TLT + AGENCY =====
MERGE (n:TLT {name:"昌平区转运中心"})
SET n.bid = 90001, n.address = "昌平区转运中心", n.location = point({latitude:40.220952, longitude:116.231034});
MERGE (n:AGENCY {bid:100260})
SET n.name = "北京市昌平区新龙城", n.address = "龙跃苑四区3号楼底商", n.phone = "010-53049073,010-53576707", n.location = point({latitude:40.07544443596149, longitude:116.3470535709328});
MATCH (a:AGENCY {bid:100260}), (t:TLT {name:"昌平区转运中心"})
MERGE (a)-[r1:IN_LINE]->(t) SET r1.cost = 189.7
MERGE (a)<-[r2:OUT_LINE]-(t) SET r2.cost = 189.7;

MERGE (n:AGENCY {bid:100280})
SET n.name = "北京市昌平区定泗路", n.address = "北七家镇定泗路苍龙街交叉口", n.phone = "010-86392987", n.location = point({latitude:40.11765281246394, longitude:116.37212849638287});
MATCH (a:AGENCY {bid:100280}), (t:TLT {name:"昌平区转运中心"})
MERGE (a)-[r1:IN_LINE]->(t) SET r1.cost = 166.2
MERGE (a)<-[r2:OUT_LINE]-(t) SET r2.cost = 166.2;

MERGE (n:TLT {name:"海淀区转运中心"})
SET n.bid = 90002, n.address = "海淀区转运中心", n.location = point({latitude:39.959893, longitude:116.2977});
MERGE (n:AGENCY {bid:100347})
SET n.name = "北京市海淀区小营", n.address = "北京市昌平区回龙观街道金燕龙大厦停车场", n.phone = "010-86483817,010-86483817,010-86483817", n.location = point({latitude:40.06177798692319, longitude:116.32706587559049});
MATCH (a:AGENCY {bid:100347}), (t:TLT {name:"海淀区转运中心"})
MERGE (a)-[r1:IN_LINE]->(t) SET r1.cost = 116.1
MERGE (a)<-[r2:OUT_LINE]-(t) SET r2.cost = 116.1;

MERGE (n:AGENCY {bid:100227})
SET n.name = "北京市海淀区万泉河", n.address = "北京市海淀区四季青镇杏石口路47号院", n.phone = "18521852356", n.location = point({latitude:39.94882822425318, longitude:116.25707017441161});
MATCH (a:AGENCY {bid:100227}), (t:TLT {name:"海淀区转运中心"})
MERGE (a)-[r1:IN_LINE]->(t) SET r1.cost = 36.8
MERGE (a)<-[r2:OUT_LINE]-(t) SET r2.cost = 36.8;

MATCH (t:TLT {name:"昌平区转运中心"}), (o:OLT {bid:8001})
MERGE (t)-[r1:IN_LINE]->(o) SET r1.cost = 383.3
MERGE (t)<-[r2:OUT_LINE]-(o) SET r2.cost = 383.3;
MATCH (t:TLT {name:"海淀区转运中心"}), (o:OLT {bid:8001})
MERGE (t)-[r1:IN_LINE]->(o) SET r1.cost = 112.3
MERGE (t)<-[r2:OUT_LINE]-(o) SET r2.cost = 112.3;

// ===== 上海片区 =====
MERGE (n:TLT {name:"浦东新区转运中心"})
SET n.bid = 90003, n.address = "浦东新区转运中心", n.location = point({latitude:31.221461, longitude:121.544346});
MERGE (n:AGENCY {bid:210057})
SET n.name = "上海市浦东新区南汇", n.address = "园春路8号", n.phone = "18821179169", n.location = point({latitude:31.035240152911637, longitude:121.73459966751048});
MATCH (a:AGENCY {bid:210057}), (t:TLT {name:"浦东新区转运中心"})
MERGE (a)-[r1:IN_LINE]->(t) SET r1.cost = 275.4
MERGE (a)<-[r2:OUT_LINE]-(t) SET r2.cost = 275.4;

MERGE (n:AGENCY {bid:210127})
SET n.name = "上海市浦东新区周浦", n.address = "川周公路3278-8号", n.phone = "021-68060322", n.location = point({latitude:31.132409729356993, longitude:121.59815370294322});
MATCH (a:AGENCY {bid:210127}), (t:TLT {name:"浦东新区转运中心"})
MERGE (a)-[r1:IN_LINE]->(t) SET r1.cost = 111.6
MERGE (a)<-[r2:OUT_LINE]-(t) SET r2.cost = 111.6;

MERGE (n:TLT {name:"奉贤区转运中心"})
SET n.bid = 90004, n.address = "奉贤区转运中心", n.location = point({latitude:30.918406, longitude:121.473945});
MERGE (n:AGENCY {bid:210017})
SET n.name = "上海市奉贤区东部", n.address = "上海市奉贤区洪庙镇洪兰路351", n.phone = "021-57171717", n.location = point({latitude:30.917752751719863, longitude:121.67587819184698});
MATCH (a:AGENCY {bid:210017}), (t:TLT {name:"奉贤区转运中心"})
MERGE (a)-[r1:IN_LINE]->(t) SET r1.cost = 192.9
MERGE (a)<-[r2:OUT_LINE]-(t) SET r2.cost = 192.9;

MERGE (n:AGENCY {bid:210442})
SET n.name = "上海市奉贤区青村", n.address = "姚家村1127号", n.phone = "021-57566663,021-57566606", n.location = point({latitude:30.916946897994983, longitude:121.57954144207972});
MATCH (a:AGENCY {bid:210442}), (t:TLT {name:"奉贤区转运中心"})
MERGE (a)-[r1:IN_LINE]->(t) SET r1.cost = 100.9
MERGE (a)<-[r2:OUT_LINE]-(t) SET r2.cost = 100.9;

MATCH (t:TLT {name:"浦东新区转运中心"}), (o:OLT {bid:8002})
MERGE (t)-[r1:IN_LINE]->(o) SET r1.cost = 68.0
MERGE (t)<-[r2:OUT_LINE]-(o) SET r2.cost = 68.0;
MATCH (t:TLT {name:"奉贤区转运中心"}), (o:OLT {bid:8002})
MERGE (t)-[r1:IN_LINE]->(o) SET r1.cost = 347.4
MERGE (t)<-[r2:OUT_LINE]-(o) SET r2.cost = 347.4;

// ===== 南京片区（讲义里玄武 TLT 与奉贤同为 bid 90004，按 name 区分）=====
MERGE (n:TLT {name:"玄武区转运中心"})
SET n.bid = 90004, n.location = point({latitude:32.048644, longitude:118.797779});
MERGE (n:AGENCY {bid:25073})
SET n.name = "江苏省南京市玄武区紫金墨香苑", n.address = "栖霞区燕尧路100号", n.phone = "025-58765331,025-83241955,025-83241881", n.location = point({latitude:32.117016089520305, longitude:118.86319310255513});
MATCH (a:AGENCY {bid:25073}), (t:TLT {name:"玄武区转运中心"})
MERGE (a)-[r1:IN_LINE]->(t) SET r1.cost = 98.0
MERGE (a)<-[r2:OUT_LINE]-(t) SET r2.cost = 98.0;

MERGE (n:AGENCY {bid:25023})
SET n.name = "江苏省南京市玄武区长江路", n.address = "观音阁10号", n.phone = "18521133265,18695799166", n.location = point({latitude:32.04803554410631, longitude:118.79190455263355});
MATCH (a:AGENCY {bid:25023}), (t:TLT {name:"玄武区转运中心"})
MERGE (a)-[r1:IN_LINE]->(t) SET r1.cost = 5.6
MERGE (a)<-[r2:OUT_LINE]-(t) SET r2.cost = 5.6;

MATCH (t:TLT {name:"玄武区转运中心"}), (o:OLT {bid:8003})
MERGE (t)-[r1:IN_LINE]->(o) SET r1.cost = 12.0
MERGE (t)<-[r2:OUT_LINE]-(o) SET r2.cost = 12.0;

// ===== 太原片区 =====
MERGE (n:TLT {name:"小店区转运中心"})
SET n.bid = 90005, n.location = point({latitude:37.736865, longitude:112.565524});
MERGE (n:AGENCY {bid:351068})
SET n.name = "山西省太原市青龙", n.address = "长治路33号经典家园停车场内13号商铺", n.phone = "0351-2025888", n.location = point({latitude:37.83589608758359, longitude:112.56059258109424});
MATCH (a:AGENCY {bid:351068}), (t:TLT {name:"小店区转运中心"})
MERGE (a)-[r1:IN_LINE]->(t) SET r1.cost = 110.3
MERGE (a)<-[r2:OUT_LINE]-(t) SET r2.cost = 110.3;

MERGE (n:AGENCY {bid:351045})
SET n.name = "山西省太原市长风街", n.address = "平阳路104号省农机公司院内", n.phone = "18636100730", n.location = point({latitude:37.809964384001226, longitude:112.55299317699505});
MATCH (a:AGENCY {bid:351045}), (t:TLT {name:"小店区转运中心"})
MERGE (a)-[r1:IN_LINE]->(t) SET r1.cost = 82.1
MERGE (a)<-[r2:OUT_LINE]-(t) SET r2.cost = 82.1;

MATCH (t:TLT {name:"小店区转运中心"}), (o:OLT {bid:8004})
MERGE (t)-[r1:IN_LINE]->(o) SET r1.cost = 149.4
MERGE (t)<-[r2:OUT_LINE]-(o) SET r2.cost = 149.4;

// ===== 郑州片区 =====
MERGE (n:TLT {name:"中原区转运中心"})
SET n.bid = 90006, n.location = point({latitude:34.74828, longitude:113.612966});
MERGE (n:AGENCY {bid:371067})
SET n.name = "河南省郑州市郑上路", n.address = "中原西路西四环西北角", n.phone = "0371-55116757,0371-68014786", n.location = point({latitude:34.74753024533005, longitude:113.57428550005442});
MATCH (a:AGENCY {bid:371067}), (t:TLT {name:"中原区转运中心"})
MERGE (a)-[r1:IN_LINE]->(t) SET r1.cost = 35.4
MERGE (a)<-[r2:OUT_LINE]-(t) SET r2.cost = 35.4;

MERGE (n:AGENCY {bid:371086})
SET n.name = "河南省郑州市颍河路", n.address = "航海西路与西三环交叉口向南300米路西中贸商务", n.phone = "19139415556", n.location = point({latitude:34.71593280680163, longitude:113.60398506929064});
MATCH (a:AGENCY {bid:371086}), (t:TLT {name:"中原区转运中心"})
MERGE (a)-[r1:IN_LINE]->(t) SET r1.cost = 36.9
MERGE (a)<-[r2:OUT_LINE]-(t) SET r2.cost = 36.9;

MATCH (t:TLT {name:"中原区转运中心"}), (o:OLT {bid:8005})
MERGE (t)-[r1:IN_LINE]->(o) SET r1.cost = 11.5
MERGE (t)<-[r2:OUT_LINE]-(o) SET r2.cost = 11.5;