MATCH (n) DETACH DELETE n;

CREATE
  (北京市转运中心:OLT {bid: 8001, name: "北京市转运中心", address: "北京市转运中心", location: point({latitude:39.904179, longitude:116.407387})}),
  (上海市转运中心:OLT {bid: 8002, name: "上海市转运中心", address: "上海市转运中心", location: point({latitude:31.230525, longitude:121.473667})}),
  (南京市转运中心:OLT {bid: 8003, name: "南京市转运中心", address: "南京市转运中心", location: point({latitude:32.059344, longitude:118.796624})}),
  (太原市转运中心:OLT {bid: 8004, name: "太原市转运中心", address: "太原市转运中心", location: point({latitude:37.870451, longitude:112.549656})}),
  (郑州市转运中心:OLT {bid: 8005, name: "郑州市转运中心", address: "郑州市转运中心", location: point({latitude:34.745551, longitude:113.624321})}),
  (北京市转运中心)-[:IN_LINE {cost:10684.9}]->(上海市转运中心),
  (北京市转运中心)<-[:OUT_LINE {cost:10684.9}]-(上海市转运中心),
  (北京市转运中心)-[:IN_LINE {cost:8993.1}]->(南京市转运中心),
  (北京市转运中心)<-[:OUT_LINE {cost:8993.1}]-(南京市转运中心),
  (南京市转运中心)-[:IN_LINE {cost:2699.4}]->(上海市转运中心),
  (南京市转运中心)<-[:OUT_LINE {cost:2699.4}]-(上海市转运中心),
  (太原市转运中心)-[:IN_LINE {cost:3609.7}]->(郑州市转运中心),
  (太原市转运中心)<-[:OUT_LINE {cost:3609.7}]-(郑州市转运中心),
  (郑州市转运中心)-[:IN_LINE {cost:5659.7}]->(南京市转运中心),
  (郑州市转运中心)<-[:OUT_LINE {cost:5659.7}]-(南京市转运中心);

MATCH (北京市转运中心:OLT {bid: 8001})
CREATE
  (昌平区转运中心:TLT {bid: 90001, name: "昌平区转运中心", address: "昌平区转运中心", location: point({latitude:40.220952, longitude:116.231034})}),
  (北京市昌平区新龙城:AGENCY {bid: 100260, name: "北京市昌平区新龙城", address: "龙跃苑四区3号楼底商", phone: "010-53049073,010-53576707", location: point({latitude:40.07544443596149, longitude:116.3470535709328})}),
  (北京市昌平区定泗路:AGENCY {bid: 100280, name: "北京市昌平区定泗路", address: "北七家镇定泗路苍龙街交叉口", phone: "010-86392987", location: point({latitude:40.11765281246394, longitude:116.37212849638287})}),
  (海淀区转运中心:TLT {bid: 90002, name: "海淀区转运中心", address: "海淀区转运中心", location: point({latitude:39.959893, longitude:116.2977})}),
  (北京市海淀区小营:AGENCY {bid: 100347, name: "北京市海淀区小营", address: "北京市昌平区回龙观街道金燕龙大厦停车场", phone: "010-86483817,010-86483817,010-86483817", location: point({latitude:40.06177798692319, longitude:116.32706587559049})}),
  (北京市海淀区万泉河:AGENCY {bid: 100227, name: "北京市海淀区万泉河", address: "北京市海淀区四季青镇杏石口路47号院", phone: "18521852356", location: point({latitude:39.94882822425318, longitude:116.25707017441161})}),
  (北京市昌平区新龙城)-[:IN_LINE {cost:189.7}]->(昌平区转运中心),
  (北京市昌平区新龙城)<-[:OUT_LINE {cost:189.7}]-(昌平区转运中心),
  (北京市昌平区定泗路)-[:IN_LINE {cost:166.2}]->(昌平区转运中心),
  (北京市昌平区定泗路)<-[:OUT_LINE {cost:166.2}]-(昌平区转运中心),
  (北京市海淀区小营)-[:IN_LINE {cost:116.1}]->(海淀区转运中心),
  (北京市海淀区小营)<-[:OUT_LINE {cost:116.1}]-(海淀区转运中心),
  (北京市海淀区万泉河)-[:IN_LINE {cost:36.8}]->(海淀区转运中心),
  (北京市海淀区万泉河)<-[:OUT_LINE {cost:36.8}]-(海淀区转运中心),
  (昌平区转运中心)-[:IN_LINE {cost:383.3}]->(北京市转运中心),
  (昌平区转运中心)<-[:OUT_LINE {cost:383.3}]-(北京市转运中心),
  (海淀区转运中心)-[:IN_LINE {cost:112.3}]->(北京市转运中心),
  (海淀区转运中心)<-[:OUT_LINE {cost:112.3}]-(北京市转运中心);

MATCH (上海市转运中心:OLT {bid: 8002})
CREATE
  (浦东新区转运中心:TLT {bid: 90003, name: "浦东新区转运中心", address: "浦东新区转运中心", location: point({latitude:31.221461, longitude:121.544346})}),
  (上海市浦东新区南汇:AGENCY {bid: 210057, name: "上海市浦东新区南汇", address: "园春路8号", phone: "18821179169", location: point({latitude:31.035240152911637, longitude:121.73459966751048})}),
  (上海市浦东新区周浦:AGENCY {bid: 210127, name: "上海市浦东新区周浦", address: "川周公路3278-8号", phone: "021-68060322", location: point({latitude:31.132409729356993, longitude:121.59815370294322})}),
  (奉贤区转运中心:TLT {bid: 90004, name: "奉贤区转运中心", address: "奉贤区转运中心", location: point({latitude:30.918406, longitude:121.473945})}),
  (上海市奉贤区东部:AGENCY {bid: 210017, name: "上海市奉贤区东部", address: "上海市奉贤区洪庙镇洪兰路351", phone: "021-57171717", location: point({latitude:30.917752751719863, longitude:121.67587819184698})}),
  (上海市奉贤区青村:AGENCY {bid: 210442, name: "上海市奉贤区青村", address: "姚家村1127号", phone: "021-57566663,021-57566606", location: point({latitude:30.916946897994983, longitude:121.57954144207972})}),
  (上海市浦东新区南汇)-[:IN_LINE {cost:275.4}]->(浦东新区转运中心),
  (上海市浦东新区南汇)<-[:OUT_LINE {cost:275.4}]-(浦东新区转运中心),
  (上海市浦东新区周浦)-[:IN_LINE {cost:111.6}]->(浦东新区转运中心),
  (上海市浦东新区周浦)<-[:OUT_LINE {cost:111.6}]-(浦东新区转运中心),
  (上海市奉贤区东部)-[:IN_LINE {cost:192.9}]->(奉贤区转运中心),
  (上海市奉贤区东部)<-[:OUT_LINE {cost:192.9}]-(奉贤区转运中心),
  (上海市奉贤区青村)-[:IN_LINE {cost:100.9}]->(奉贤区转运中心),
  (上海市奉贤区青村)<-[:OUT_LINE {cost:100.9}]-(奉贤区转运中心),
  (浦东新区转运中心)-[:IN_LINE {cost:68.0}]->(上海市转运中心),
  (浦东新区转运中心)<-[:OUT_LINE {cost:68.0}]-(上海市转运中心),
  (奉贤区转运中心)-[:IN_LINE {cost:347.4}]->(上海市转运中心),
  (奉贤区转运中心)<-[:OUT_LINE {cost:347.4}]-(上海市转运中心);

MATCH (南京市转运中心:OLT {bid: 8003})
CREATE
  (玄武区转运中心:TLT {bid: 90004, name: "玄武区转运中心", location: point({latitude:32.048644, longitude:118.797779})}),
  (江苏省南京市玄武区紫金墨香苑:AGENCY {bid: 25073, name: "江苏省南京市玄武区紫金墨香苑", address: "栖霞区燕尧路100号", phone: "025-58765331,025-83241955,025-83241881", location: point({latitude:32.117016089520305, longitude:118.86319310255513})}),
  (江苏省南京市玄武区长江路:AGENCY {bid: 25023, name: "江苏省南京市玄武区长江路", address: "观音阁10号", phone: "18521133265,18695799166", location: point({latitude:32.04803554410631, longitude:118.79190455263355})}),
  (江苏省南京市玄武区紫金墨香苑)-[:IN_LINE {cost:98.0}]->(玄武区转运中心),
  (江苏省南京市玄武区紫金墨香苑)<-[:OUT_LINE {cost:98.0}]-(玄武区转运中心),
  (江苏省南京市玄武区长江路)-[:IN_LINE {cost:5.6}]->(玄武区转运中心),
  (江苏省南京市玄武区长江路)<-[:OUT_LINE {cost:5.6}]-(玄武区转运中心),
  (玄武区转运中心)-[:IN_LINE {cost:12.0}]->(南京市转运中心),
  (玄武区转运中心)<-[:OUT_LINE {cost:12.0}]-(南京市转运中心);

MATCH (太原市转运中心:OLT {bid: 8004})
CREATE
  (小店区转运中心:TLT {bid: 90005, name: "小店区转运中心", location: point({latitude:37.736865, longitude:112.565524})}),
  (山西省太原市青龙:AGENCY {bid: 351068, name: "山西省太原市青龙", address: "长治路33号经典家园停车场内13号商铺", phone: "0351-2025888", location: point({latitude:37.83589608758359, longitude:112.56059258109424})}),
  (山西省太原市长风街:AGENCY {bid: 351045, name: "山西省太原市长风街", address: "平阳路104号省农机公司院内", phone: "18636100730", location: point({latitude:37.809964384001226, longitude:112.55299317699505})}),
  (山西省太原市青龙)-[:IN_LINE {cost:110.3}]->(小店区转运中心),
  (山西省太原市青龙)<-[:OUT_LINE {cost:110.3}]-(小店区转运中心),
  (山西省太原市长风街)-[:IN_LINE {cost:82.1}]->(小店区转运中心),
  (山西省太原市长风街)<-[:OUT_LINE {cost:82.1}]-(小店区转运中心),
  (小店区转运中心)-[:IN_LINE {cost:149.4}]->(太原市转运中心),
  (小店区转运中心)<-[:OUT_LINE {cost:149.4}]-(太原市转运中心);

MATCH (郑州市转运中心:OLT {bid: 8005})
CREATE
  (中原区转运中心:TLT {bid: 90006, name: "中原区转运中心", location: point({latitude:34.74828, longitude:113.612966})}),
  (河南省郑州市郑上路:AGENCY {bid: 371067, name: "河南省郑州市郑上路", address: "中原西路西四环西北角", phone: "0371-55116757,0371-68014786", location: point({latitude:34.74753024533005, longitude:113.57428550005442})}),
  (河南省郑州市颍河路:AGENCY {bid: 371086, name: "河南省郑州市颍河路", address: "航海西路与西三环交叉口向南300米路西中贸商务", phone: "19139415556", location: point({latitude:34.71593280680163, longitude:113.60398506929064})}),
  (河南省郑州市郑上路)-[:IN_LINE {cost:35.4}]->(中原区转运中心),
  (河南省郑州市郑上路)<-[:OUT_LINE {cost:35.4}]-(中原区转运中心),
  (河南省郑州市颍河路)-[:IN_LINE {cost:36.9}]->(中原区转运中心),
  (河南省郑州市颍河路)<-[:OUT_LINE {cost:36.9}]-(中原区转运中心),
  (中原区转运中心)-[:IN_LINE {cost:11.5}]->(郑州市转运中心),
  (中原区转运中心)<-[:OUT_LINE {cost:11.5}]-(郑州市转运中心);