<!DOCTYPE html>
<html xml:lang="${cmsfn.language()}" lang="${cmsfn.language()}">
  <head>
    [@cms.page /]
    [#assign siteRoot = cmsfn.root(content, "mgnl:page")!content ]

    <meta charset="utf-8" />
    <title>${siteRoot.title!}: ${content.windowTitle!}</title>
    <meta name="viewport" content="width=device-width, initial-scale=1, user-scalable=no" />
    <meta name="description" content="${content.description!}" />
    <meta name="keywords" content="${content.keywords!}" />
    [#assign site = sitefn.site()!]
    [#assign theme = sitefn.theme(site)!]
    [#list theme.cssFiles as cssFile]
    <link rel="stylesheet" type="text/css" href="${cssFile.link}" media="${cssFile.media}" />
    [/#list]
    <link rel="stylesheet" href="https://fonts.googleapis.com/icon?family=Material+Icons">
  </head>

  <body class="hip-page hip-images-page ${cmsfn.language()}">
    <!-- Wrapper start -->
    <div id="wrapper">
      [#include "../includes/header.ftl"]

      <!-- Main -->
      <div id="main" class="alt">
        <section id="one" class="tiles">
          <div class="inner">
            [#if content.showBreadcrumb?has_content && content.showBreadcrumb]
              <ul class="breadcrumb">
              [#list cmsfn.ancestors(content, "mgnl:page") as ancestor ]
                [#if (!ancestor?is_first)]
                  <li>
                    <a href="${cmsfn.link(ancestor)}">${ancestor.title!}</a>
                    [#if (!ancestor?is_last)]
                      <span aria-hidden="true" class="material-icons">chevron_right</span>
                    [/#if]
                  </li>
                [/#if]
              [/#list]
              </ul>
            [/#if]

            <header class="major">
              <h1>${content.title!}</h1>
            </header>

            <div class="content">
            [#if content.teaser?has_content]
              <p>${cmsfn.decode(content).teaser!}</p>
            [/#if]

              [#-- Page size: positive integer from page configuration, otherwise 10 --]
              [#assign perPage = 10]
              [#if content.imagesPerPage?has_content]
                [#assign perPageRaw = content.imagesPerPage?string?trim]
                [#if perPageRaw?matches("^[0-9]+$")]
                  [#assign perPageCandidate = perPageRaw?number]
                  [#if perPageCandidate > 0]
                    [#assign perPage = perPageCandidate]
                  [/#if]
                [/#if]
              [/#if]

              [#-- Resolve the DAM folder from the damLinkField value (jcr:<uuid>) --]
              [#assign folder = ""]
              [#if content.damFolder?has_content]
                [#assign folderId = content.damFolder?string]
                [#if folderId?starts_with("jcr:")]
                  [#assign folderId = folderId?substring(4)]
                [/#if]
                [#if folderId?has_content]
                  [#assign folder = cmsfn.contentById(folderId, "dam")!""]
                [/#if]
              [/#if]

              [#-- Collect direct child image assets --]
              [#assign entries = []]
              [#if folder?has_content]
                [#list cmsfn.children(folder, "mgnl:asset") as asset]
                  [#assign contentNode = asset["jcr:content"]!""]
                  [#assign mimeType = ""]
                  [#if contentNode?has_content]
                    [#assign mimeType = contentNode["jcr:mimeType"]!""]
                  [/#if]
                  [#if mimeType?starts_with("image/")]
                    [#assign caption = (asset["caption"]!"")?string]
                    [#assign dateValue = asset["dc:date"]!""]
                    [#if !dateValue?is_date]
                      [#assign dateValue = asset["jcr:created"]!""]
                    [/#if]
                    [#assign timestamp = 0]
                    [#assign dateText = ""]
                    [#if dateValue?is_date]
                      [#assign timestamp = dateValue?long]
                      [#assign dateText = dateValue?string("yyyy-MM-dd")]
                    [/#if]
                    [#assign inverted = 9999999999999 - timestamp]
                    [#assign fileName = asset.@name!""]
                    [#assign sortKey = inverted?string("0000000000000") + "|" + fileName?lower_case]
                    [#assign itemKey = "jcr:" + asset.@uuid]
                    [#assign imageUrl = damfn.getAssetLink(itemKey)!""]
                    [#assign entries = entries + [{
                      "sortKey": sortKey,
                      "caption": caption,
                      "alt": caption,
                      "dateText": dateText,
                      "imageUrl": imageUrl
                    }]]
                  [/#if]
                [/#list]
              [/#if]

              [#-- Sort: date DESC, filename ASC --]
              [#assign sorted = []]
              [#if entries?size > 0]
                [#assign sorted = entries?sort_by("sortKey")]
              [/#if]

              [#-- Pagination --]
              [#assign total = sorted?size]
              [#assign pageCount = 1]
              [#if total > 0]
                [#assign pageCount = ((total + perPage - 1) / perPage)?int]
              [/#if]

              [#assign pageNo = 1]
              [#assign pageParam = (ctx.request.getParameter("page")!"")?trim]
              [#if pageParam?has_content && pageParam?matches("^[0-9]+$")]
                [#assign requestedPage = pageParam?number]
                [#if requestedPage > 0]
                  [#assign pageNo = requestedPage]
                [/#if]
              [/#if]
              [#if pageNo > pageCount]
                [#assign pageNo = pageCount]
              [/#if]

              [#assign pageEntries = []]
              [#if total > 0]
                [#assign pageIndex = pageNo - 1]
                [#assign pageEntries = sorted?chunk(perPage)[pageIndex]]
              [/#if]

              [#-- Image rows --]
              [#if pageEntries?size > 0]
              <div class="hip-images-list">
                [#list pageEntries as entry]
                <div class="row hip-image-row">
                  <div class="col-4 col-12-small hip-image-meta">
                    <div class="hip-image-caption">${entry.caption}</div>
                    <div class="hip-image-date">${entry.dateText}</div>
                  </div>
                  <div class="col-8 col-12-small hip-image-picture">
                    <img src="${entry.imageUrl}" alt="${entry.alt}" loading="lazy" />
                  </div>
                </div>
                [/#list]
              </div>
              [/#if]

              [#-- Pagination bar --]
              [#if pageCount > 1]
              [#assign pageBaseUrl = cmsfn.link(content)]
              [#assign lblPrev = i18n.get("hip.page.images.pagination.previous")!""]
              [#assign lblNext = i18n.get("hip.page.images.pagination.next")!""]
              [#assign lblPage = i18n.get("hip.page.images.pagination.page")!""]
              <ul class="pagination hip-images-pagination">
                <li>
                  [#if pageNo > 1]
                  <a class="page" href="${pageBaseUrl}?page=${pageNo - 1}" title="${lblPrev}" aria-label="${lblPrev}">&laquo;</a>
                  [#else]
                  <span class="page" title="${lblPrev}" aria-label="${lblPrev}">&laquo;</span>
                  [/#if]
                </li>
                [#list 1..pageCount as p]
                <li>
                  [#if p == pageNo]
                  <span class="page active" aria-current="page" title="${lblPage} ${p}" aria-label="${lblPage} ${p}">${p}</span>
                  [#else]
                  <a class="page" href="${pageBaseUrl}?page=${p}" title="${lblPage} ${p}" aria-label="${lblPage} ${p}">${p}</a>
                  [/#if]
                </li>
                [/#list]
                <li>
                  [#if pageNo < pageCount]
                  <a class="page" href="${pageBaseUrl}?page=${pageNo + 1}" title="${lblNext}" aria-label="${lblNext}">&raquo;</a>
                  [#else]
                  <span class="page" title="${lblNext}" aria-label="${lblNext}">&raquo;</span>
                  [/#if]
                </li>
              </ul>
              [/#if]
            </div>
          </div>
        </section>
      </div>

      [#include "../includes/footer-home.ftl"]
    </div>
    <!-- Wrapper end -->
    <!-- Scripts -->
    ${resfn.js(["/hip-module/webresources/js/.*js"])}
  </body>
</html>
