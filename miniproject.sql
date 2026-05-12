create database minisocialnetwork;
use minisocialnetwork;

-- bảng users
create table users (
    user_id int primary key auto_increment,
    username varchar(50) unique not null,
    password varchar(255) not null,
    email varchar(100) unique not null,
    created_at datetime default current_timestamp
) engine=innodb;

-- bảng posts
create table posts (
    post_id int primary key auto_increment,
    user_id int not null,
    content text not null,
    like_count int default 0,
    comment_count int default 0,
    created_at datetime default current_timestamp,
    foreign key (user_id) references users(user_id)
) engine=innodb;

-- bảng comments
create table comments (
    comment_id int primary key auto_increment,
    post_id int not null,
    user_id int not null,
    content text not null,
    created_at datetime default current_timestamp,
    foreign key (post_id) references posts(post_id) on delete cascade,
    foreign key (user_id) references users(user_id)
) engine=innodb;

-- bảng likes
create table likes (
    like_id int primary key auto_increment,
    user_id int not null,
    post_id int not null,
    created_at datetime default current_timestamp,
    foreign key (user_id) references users(user_id),
    foreign key (post_id) references posts(post_id) on delete cascade,
    unique (user_id, post_id)
) engine=innodb;

-- bảng friends
create table friends (
    friendship_id int primary key auto_increment,
    user_id int not null,
    friend_id int not null,
    status enum('pending', 'accepted') default 'pending',
    created_at datetime default current_timestamp,
    foreign key (user_id) references users(user_id),
    foreign key (friend_id) references users(user_id),
    constraint chk_not_self_friend check (user_id <> friend_id)
) engine=innodb;

-- chặn kết bạn ngược
create unique index idx_unique_friendship 
on friends ((least(user_id, friend_id)), (greatest(user_id, friend_id)));

delimiter $$

-- tăng like
create trigger trg_after_like_insert
after insert on likes
for each row
begin
    update posts set like_count = like_count + 1 where post_id = new.post_id;
end$$

-- giảm like
create trigger trg_after_like_delete
after delete on likes
for each row
begin
    update posts set like_count = like_count - 1 where post_id = old.post_id;
end$$

-- tăng bl
create trigger trg_after_comment_insert
after insert on comments
for each row
begin
    update posts set comment_count = comment_count + 1 where post_id = new.post_id;
end$$

-- giảm bình luận
create trigger trg_after_comment_delete
after delete on comments
for each row
begin
    update posts set comment_count = comment_count - 1 where post_id = old.post_id;
end$$

delimiter ;

delimiter $$

-- đki thành viên
create procedure sp_register_user(in p_username varchar(50), in p_password varchar(255), in p_email varchar(100))
begin
    insert into users (username, password, email) values (p_username, p_password, p_email);
end$$

-- xoá tk
create procedure sp_delete_account(in p_user_id int)
begin
    declare exit handler for sqlexception
    begin
        rollback;
    end;

    start transaction;
        delete from likes where user_id = p_user_id;
        delete from comments where user_id = p_user_id;
        delete from friends where user_id = p_user_id or friend_id = p_user_id;
        delete from posts where user_id = p_user_id;
        delete from users where user_id = p_user_id;
    commit;
end$$

-- gợi ý kb
create procedure sp_suggest_friends(in p_user_id int)
begin
    with my_friends as (
        select friend_id as id from friends where user_id = p_user_id and status = 'accepted'
        union
        select user_id as id from friends where friend_id = p_user_id and status = 'accepted'
    )
    select f.friend_id as suggested_user, count(*) as mutual_friends
    from friends f
    join my_friends mf on f.user_id = mf.id
    where f.status = 'accepted' and f.friend_id <> p_user_id
    and f.friend_id not in (select id from my_friends)
    group by f.friend_id
    order by mutual_friends desc;
end$$

delimiter ;

-- xem thống kế( người dùng) 
create view view_user_report as
select 
    u.user_id, u.username, 
    count(distinct p.post_id) as total_posts,
    count(distinct l.like_id) as total_likes_given
from users u
left join posts p on u.user_id = p.user_id
left join likes l on u.user_id = l.user_id
group by u.user_id;


call sp_register_user('an_nhien', 'pass1', 'an@gmail.com');
call sp_register_user('binh_minh', 'pass2', 'binh@gmail.com');
call sp_register_user('chi_bao', 'pass3', 'chi@gmail.com');

-- test đăng bài
insert into posts (user_id, content) values (1, 'chào ngày mới tươi đẹp!');

-- test ng like
insert into likes (user_id, post_id) values (2, 1);
insert into likes (user_id, post_id) values (3, 1);

-- kiểm tra like_count
select content, like_count from posts;

-- thử kết bạn chéo
insert into friends (user_id, friend_id, status) values (1, 2, 'accepted'); -- an bạn bình
insert into friends (user_id, friend_id, status) values (2, 3, 'accepted'); -- bình bạn chi

call sp_suggest_friends(1);

-- xoá tk chi
call sp_delete_account(3);

-- like an giảm 1 và chi bị xoá 
select content, like_count from posts;