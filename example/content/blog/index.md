---
title: Archive
layout: base
paginate: 2
collectionSrc: blog
---
# Archive

{% for post in pagination.pages %}
- [{{ post.title }}]({{ post.url }}) — {{ post.date }}
{% endfor %}
