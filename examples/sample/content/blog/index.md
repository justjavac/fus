---
title: Archive
layout: base
paginate: 2
collectionSrc: blog
---
# Archive

{% for post in pagination.pages %}
- [{{ post.title }}]({{ page.root }}{{ post.url }}) — {{ post.date }}
{% endfor %}

The theme draws the prev/next links for a paginated page.
