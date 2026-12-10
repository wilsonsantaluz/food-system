import { useState } from "react";
import { Box, List, ListItemButton, ListItemText, Stack, Typography } from "@mui/material";
import { EmptyState, PageHeader, SectionCard } from "../../shared/components/admin/primitives";
import { DOCS_VIDEO_BASE, docsTopics } from "./docsTopics";

/** Menu Docs: tópicos de ajuda e o tutorial em vídeo (hospedado no servidor de releases). */
export function DocsPage() {
  const [topicId, setTopicId] = useState(docsTopics[0].id);
  const [videoFailed, setVideoFailed] = useState(false);
  const topic = docsTopics.find(item => item.id === topicId) ?? docsTopics[0];

  return <>
    <PageHeader title="Docs" description="Tutoriais e orientações de uso do sistema." />
    <Stack direction={{ xs: "column", md: "row" }} spacing={2} alignItems="flex-start">
      <Box component="nav" aria-label="Tópicos" sx={{ width: { xs: "100%", md: 280 }, flex: "none" }}>
        <List disablePadding sx={{ border: 1, borderColor: "divider", borderRadius: 1,
          backgroundColor: "background.paper" }}>
          {docsTopics.map(item => <ListItemButton key={item.id} selected={item.id === topic.id}
            onClick={() => { setTopicId(item.id); setVideoFailed(false); }}>
            <ListItemText primary={item.title} secondary={item.summary}
              slotProps={{ primary: { sx: { fontSize: 14, fontWeight: 600 } },
                secondary: { sx: { fontSize: 12.5 } } }} />
          </ListItemButton>)}
        </List>
      </Box>
      <Stack spacing={2} sx={{ flex: 1, minWidth: 0 }}>
        {topic.video && <SectionCard title="Vídeo" description={`Duração: ${topic.video.duration}`}>
          {videoFailed
            ? <EmptyState title="Vídeo indisponível"
                description="O vídeo fica no servidor de releases e precisa de internet. Siga o passo a passo abaixo." />
            : <Box component="video" controls preload="metadata" aria-label={topic.title}
                src={`${DOCS_VIDEO_BASE}/${topic.video.file}`}
                onError={() => setVideoFailed(true)}
                sx={{ display: "block", width: "100%", maxHeight: 520, backgroundColor: "#000" }} />}
        </SectionCard>}
        <SectionCard title={topic.title}>
          <Stack spacing={2} sx={{ p: 2.5 }}>
            {topic.sections.map(section => <Box key={section.heading}>
              <Typography component="h2" sx={{ fontSize: 15, fontWeight: 600, mb: 0.5 }}>
                {section.heading}</Typography>
              <Box component="ul" sx={{ m: 0, pl: 2.5, color: "text.secondary", fontSize: 14 }}>
                {section.steps.map(step => <li key={step}>{step}</li>)}
              </Box>
            </Box>)}
          </Stack>
        </SectionCard>
      </Stack>
    </Stack>
  </>;
}
