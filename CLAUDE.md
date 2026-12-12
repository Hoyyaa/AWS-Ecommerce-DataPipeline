# Dự án: Olist E-commerce Data Platform trên AWS

Tệp này là bối cảnh dự án cho Claude Code. Đặt ở gốc repo với tên `CLAUDE.md`.

## 1. Mục tiêu
Portfolio project Data Engineer để ứng tuyển vị trí **Fresher Data Engineer tại TC Data** (Quận 7, TP.HCM). Công ty chuyên về Microsoft Fabric, Azure, Power BI, nhưng dự án này làm trên AWS. Các yêu cầu của JD cần thể hiện được:
- SQL mạnh, data modeling (star schema)
- ETL/ELT với Python, hiểu Data Lakehouse
- Power BI
- Tài liệu hóa thiết kế (code, testing, migration) và khả năng trình bày
- Tiếng Anh: README, design doc, demo viết bằng **tiếng Anh**

## 2. Bài toán nghiệp vụ
Một sàn TMĐT chạy báo cáo trực tiếp trên database vận hành nên chậm và khó tin cậy. Xây data platform để trả lời: **giao trễ ảnh hưởng thế nào đến điểm review, và do seller hay tuyến vận chuyển (bang) nào?** Điểm nhấn: pipeline phải **chứng minh được số liệu đúng** (đối soát, test chất lượng, chạy lại an toàn).

Dataset: Olist Brazilian E-commerce (9 file CSV, tổng 1.550.922 dòng).

## 3. Kiến trúc
```
Postgres (Docker, hệ thống nguồn)
   | script Python export
   v
S3 Bronze (Parquet)  --> Athena (kiểm tra, đối soát)
   | COPY (truncate-and-load)
   v
Redshift Serverless: raw --dbt--> staging > intermediate > marts (star schema)
   v
Power BI (connector Amazon Redshift)
Airflow (Docker local) điều phối toàn bộ
```
Tùy chọn sau cùng: Glue ETL (PySpark) cho bước Bronze -> Silver nếu còn thời gian. Step Functions **không dùng** (Airflow đã đảm nhiệm).

## 4. Môi trường AWS
- Region: **ap-southeast-1 (Singapore)**. S3, Redshift, Athena phải cùng region.
- Tài khoản đã có sẵn (tạo từ trước): S3 bucket `olist-ecom-s3-bucket` (có `landing/*.csv`), Redshift Serverless workgroup `olist-wg` (namespace `olist-de-ns`, base 4 RPU, đang public), budget `nyc-taxi` 1 USD/tháng (của dự án khác). **Chưa quyết định tái dùng hay tạo mới, hỏi người dùng trước khi tạo hoặc xóa.**
- Truy cập AWS qua AWS MCP hoặc AWS CLI. Endpoint AWS MCP: `https://aws-mcp.us-east-1.api.aws/mcp`, đặt `AWS_REGION=ap-southeast-1` cho thao tác.

## 5. Quy tắc làm việc (bắt buộc)
1. **Không dùng root.** Dùng IAM user/role quyền hẹp (S3, Redshift Serverless, Athena, Glue Catalog, Budgets).
2. **Hỏi người dùng trước** mọi thao tác tạo, sửa, xóa tài nguyên AWS (có tính phí). Thao tác chỉ đọc thì tự do.
3. Mật khẩu và khóa nằm trong `.env` (đã `.gitignore`), không commit, không in ra log.
4. Không commit dữ liệu (`data/` nằm trong `.gitignore`).
5. Dựng AWS **thủ công/CLI trước**, chưa dùng Terraform (người dùng chưa vững AWS cơ bản).
6. Chỉ dùng dữ liệu thật của Olist, không sinh dữ liệu giả. Không mô phỏng dữ liệu đến theo ngày.
7. Dự án này **không** gồm Kafka/Debezium/CDC (đó là dự án riêng).
8. Bản đầu dùng **truncate-and-load** cho bước COPY vào Redshift raw, nâng cấp incremental sau. Gói thao tác trong transaction (dùng `DELETE` thay `TRUNCATE` nếu cần rollback). Thêm cột `_loaded_at`, `_source_file`.
9. Đặt AWS Budgets riêng cho dự án trước khi chạy tài nguyên tốn tiền. Chụp màn hình/quay demo rồi mới xóa tài nguyên.

## 6. Cấu trúc repo
```
docker/   compose cho Postgres, Airflow
sql/      DDL nguồn, DDL Redshift raw
export/   script Python Postgres -> Parquet -> S3
dbt/      project dbt (staging, intermediate, marts, tests)
airflow/  DAG
docs/     design doc, báo cáo đối soát, sơ đồ
data/     CSV gốc (gitignore)
```

## 7. Lộ trình và tiêu chí hoàn thành
| # | Giai đoạn | Xong khi |
|---|---|---|
| 0 | Repo, `.gitignore`, `.env`, IAM user, Budget | Repo có cấu trúc; Budget hoạt động |
| 1 | Postgres Docker + nạp 9 CSV vào schema `src` | Số dòng khớp bảng ở mục 9 và khớp `wc -l` CSV |
| 2 | Export Postgres -> Parquet -> S3 `bronze/` | Athena đếm dòng khớp nguồn |
| 3 | Redshift schema `raw` + COPY từ Parquet | Số dòng raw khớp S3; chạy 2 lần không đổi số dòng |
| 4 | dbt staging -> intermediate -> marts + test | `dbt test` xanh; tổng tiền mart khớp raw |
| 5 | Airflow DAG: export -> COPY -> dbt run -> dbt test | DAG chạy end-to-end, fail khi test hoặc đối soát lệch |
| 6 | Power BI 3 trang, README (EN), design doc, demo 3-5 phút | Hồ sơ hoàn chỉnh |

Thứ tự ưu tiên khi thiếu thời gian: star schema + test + đối soát > dashboard > README > Airflow > Glue.

## 8. DDL hệ thống nguồn (schema `src`, không đặt khóa chính)
Không đặt PK vì `order_reviews.review_id` và `geolocation` có trùng, việc xử lý trùng thuộc tầng staging. Zip code để `text` để giữ số 0 đầu.
```sql
CREATE SCHEMA IF NOT EXISTS src;
CREATE TABLE src.customers (customer_id text, customer_unique_id text, customer_zip_code_prefix text, customer_city text, customer_state text);
CREATE TABLE src.geolocation (geolocation_zip_code_prefix text, geolocation_lat double precision, geolocation_lng double precision, geolocation_city text, geolocation_state text);
CREATE TABLE src.orders (order_id text, customer_id text, order_status text, order_purchase_timestamp timestamp, order_approved_at timestamp, order_delivered_carrier_date timestamp, order_delivered_customer_date timestamp, order_estimated_delivery_date timestamp);
CREATE TABLE src.order_items (order_id text, order_item_id int, product_id text, seller_id text, shipping_limit_date timestamp, price numeric(10,2), freight_value numeric(10,2));
CREATE TABLE src.order_payments (order_id text, payment_sequential int, payment_type text, payment_installments int, payment_value numeric(10,2));
CREATE TABLE src.order_reviews (review_id text, order_id text, review_score int, review_comment_title text, review_comment_message text, review_creation_date timestamp, review_answer_timestamp timestamp);
CREATE TABLE src.products (product_id text, product_category_name text, product_name_lenght int, product_description_lenght int, product_photos_qty int, product_weight_g int, product_length_cm int, product_height_cm int, product_width_cm int);
CREATE TABLE src.sellers (seller_id text, seller_zip_code_prefix text, seller_city text, seller_state text);
CREATE TABLE src.product_category_name_translation (product_category_name text, product_category_name_english text);
```
Nạp bằng `\copy src.<bảng> FROM '/data/<file>.csv' CSV HEADER` (cột review có xuống dòng trong ngoặc kép, `CSV HEADER` xử lý được).

## 9. Số dòng kỳ vọng
| Bảng | Số dòng |
|---|---|
| customers | 99.441 |
| geolocation | 1.000.163 |
| order_items | 112.650 |
| order_payments | 103.886 |
| order_reviews | 99.224 |
| orders | 99.441 |
| products | 32.951 |
| sellers | 3.095 |
| product_category_name_translation | 71 |
| **Tổng** | **1.550.922** |

## 10. Mô hình dữ liệu (marts)
- Fact: `fact_order_items` (grain: một dòng mỗi item trong đơn), `fact_payments`, `fact_reviews`
- Dim: `dim_customer`, `dim_seller`, `dim_product`, `dim_date`, `dim_geolocation`
- Chỉ số: số ngày giao trễ so với dự kiến, điểm review, doanh thu, tỷ lệ trễ theo seller và theo bang

Bẫy dữ liệu phải xử lý:
- Join `order_items` với `order_payments` làm nhân đôi doanh thu: gộp payments theo đơn trước.
- `customer_id` khác `customer_unique_id` (khách quay lại có nhiều `customer_id`).
- `geolocation` trùng zip code: lấy một dòng đại diện mỗi zip.
- `order_reviews.review_id` trùng.
- Một số đơn thiếu ngày giao hoặc trạng thái chưa hoàn tất.

## 11. Chất lượng và đối soát
- Test dbt: `unique`, `not_null`, `relationships`, `accepted_values`.
- Test tùy chỉnh: tổng tiền mart khớp raw; số đơn khớp; không có đơn mồ côi.
- **Đối soát ba điểm** nguồn (Postgres) <-> S3 <-> Redshift: số dòng và tổng tiền; lệch thì DAG fail.
- Báo cáo đối soát 1 trang cho README.
- Chạy lại an toàn: chạy 2 lần cho cùng kết quả.

## 12. Dashboard Power BI (3 trang)
1. Doanh thu và đơn hàng theo thời gian, danh mục
2. Giao hàng và review: tỷ lệ trễ, điểm review theo mức trễ
3. Hiệu suất seller và bang

Redshift cần public access với security group chỉ mở cho IP của người dùng (chỉ để demo).

## 13. Hướng nâng cấp (ghi vào README mục "Scaling considerations")
Khi dữ liệu tăng x100: export theo watermark, partition S3 theo ngày, `COPY` chỉ partition mới vào bảng tạm rồi `MERGE`, dbt incremental cho fact lớn, chọn sort key/dist key, dữ liệu nguội ra S3 truy vấn bằng Spectrum/Athena, xử lý dữ liệu đến trễ bằng cửa sổ chồng lấp, backfill qua tham số ngày của Airflow.

## 14. Sản phẩm bàn giao
Repo GitHub; README tiếng Anh (bài toán, sơ đồ, cách chạy, quyết định thiết kế); design doc; mapping source -> target; báo cáo đối soát và chi phí thực tế; file Power BI; video demo 3-5 phút.

## 15. Việc đầu tiên
1. Xác nhận với người dùng: tái dùng bucket/workgroup hiện có hay tạo mới.
2. Tạo cấu trúc repo, `.gitignore`, `.env.example`.
3. Viết `docker/docker-compose.yml` (Postgres 16, mount `../data:/data:ro`) và `sql/01_source_schema.sql` theo mục 8.
4. Nạp CSV, kiểm tra số dòng theo mục 9.